{-# LANGUAGE OverloadedStrings #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE BlockArguments #-}
-- | Gerador de carga do teste de estresse. Cada usuário virtual faz login,
-- guarda o cookie da sessão e dispara requisições até o tempo acabar.
--
-- Compilar: ghc -O2 -threaded -rtsopts Test/Stress/Carga.hs -outputdir build/stress -o build/stress/carga
-- Rodar:    build/stress/carga leitura 50 30 +RTS -N
--           build/stress/carga escrita 20 30 +RTS -N
--           build/stress/carga concorrencia 50 +RTS -N
module Main (main) where

import Control.Concurrent (threadDelay)
import Control.Concurrent.Async (concurrently, forConcurrently, replicateConcurrently)
import Control.Concurrent.MVar (newEmptyMVar, readMVar, putMVar)
import Control.Exception (SomeException, try)
import Control.Monad (forM_, unless)
import qualified Data.ByteString.Char8 as B
import qualified Data.ByteString.Lazy as BL
import Data.List (sort)
import qualified Data.Map.Strict as Map
import Data.Time.Clock (UTCTime, addUTCTime, diffUTCTime, getCurrentTime)
import Network.HTTP.Client
import Network.HTTP.Types (statusCode)
import System.Environment (getArgs, lookupEnv)
import System.Exit (exitFailure)
import System.Random (randomRIO)
import Text.Printf (printf)

data Medida = Medida
    { rota :: String
    , segundos :: Double
    , sucesso :: Bool
    }

data Alvos = Alvos
    { alunos :: [B.ByteString]
    , cursos :: [B.ByteString]
    , matriculas :: [B.ByteString]
    }

main :: IO ()
main = do
    argumentos <- getArgs
    base <- maybe "http://localhost:8090" id <$> lookupEnv "ESTRESSE_URL"
    gerente <- newManager defaultManagerSettings { managerConnCount = 1000, managerResponseTimeout = responseTimeoutMicro 60000000 }
    case argumentos of
        ["leitura", usuarios, duracao] -> rodarPorTempo gerente base (read usuarios) (read duracao) leitura
        ["escrita", usuarios, duracao] -> rodarPorTempo gerente base (read usuarios) (read duracao) escrita
        ["concorrencia", usuarios] -> concorrencia gerente base (read usuarios)
        _ -> do
            putStrLn "Uso: carga leitura|escrita <usuarios> <segundos>  ou  carga concorrencia <usuarios>"
            exitFailure

-- | Cada usuário virtual tem a própria sessão (cookie) e repete o cenário até o prazo.
rodarPorTempo :: Manager -> String -> Int -> Int -> (Manager -> String -> Alvos -> CookieJar -> IO (Medida, CookieJar)) -> IO ()
rodarPorTempo gerente base usuarios duracao cenario = do
    sessaoInicial <- entrar gerente base
    alvos <- descobrirAlvos gerente base sessaoInicial
    sessoes <- replicateConcurrently usuarios (entrar gerente base)
    inicio <- getCurrentTime
    let prazo = addUTCTime (fromIntegral duracao) inicio
    medidas <- concat <$> forConcurrently sessoes (repetirAte prazo [] (cenario gerente base alvos))
    fim <- getCurrentTime
    relatorio usuarios (realToFrac (diffUTCTime fim inicio)) medidas

repetirAte :: UTCTime -> [Medida] -> (CookieJar -> IO (Medida, CookieJar)) -> CookieJar -> IO [Medida]
repetirAte prazo acumulado passo sessao = do
    agora <- getCurrentTime
    if agora >= prazo
        then pure acumulado
        else do
            (medida, sessaoNova) <- passo sessao
            repetirAte prazo (medida : acumulado) passo sessaoNova

-- | Mistura de leituras parecida com o uso real: painel com e sem filtro, listas e páginas de detalhe.
leitura :: Manager -> String -> Alvos -> CookieJar -> IO (Medida, CookieJar)
leitura gerente base alvos sessao = do
    sorteio <- randomRIO (1, 10 :: Int)
    aluno <- escolher (alunos alvos)
    matricula <- escolher (matriculas alvos)
    let (nome, caminho) = case sorteio of
            n | n <= 3 -> ("painel", "/")
            n | n <= 5 -> ("painel com filtro", "/?curso=C001&situacao=reprovado")
            6 -> ("lista de alunos", "/Students")
            7 -> ("lista de cursos", "/Courses")
            8 -> ("boletim do aluno", "/ShowStudent?studentId=" <> B.unpack aluno)
            _ -> ("matrícula", "/ShowEnrollment?enrollmentId=" <> B.unpack matricula)
    pedir gerente sessao nome (base <> caminho) id esperaOk

-- | Lança notas em matrículas ativas sorteadas. Sucesso é o redirecionamento depois de gravar.
escrita :: Manager -> String -> Alvos -> CookieJar -> IO (Medida, CookieJar)
escrita gerente base alvos sessao = do
    matricula <- escolher (matriculas alvos)
    valor <- randomRIO (0, 1000 :: Int)
    let corpo =
            [ ("enrollmentId", matricula)
            , ("description", "Carga")
            , ("value", B.pack (show (fromIntegral valor / 100 :: Double)))
            , ("weight", "1")
            ]
    pedir gerente sessao "lançar nota" (base <> "/CreateGrade") (urlEncodedBody corpo) esperaRedirecionamento

-- | Muitos usuários tentam trocar a mesma matrícula ao mesmo tempo, cada um para um curso
-- diferente. O correto é exatamente uma troca dar certo e todas as outras serem recusadas.
concorrencia :: Manager -> String -> Int -> IO ()
concorrencia gerente base usuarios = do
    sessaoInicial <- entrar gerente base
    alvos <- descobrirAlvos gerente base sessaoInicial
    matricula <- escolher (matriculas alvos)
    sessoes <- replicateConcurrently usuarios (entrar gerente base)
    largada <- newEmptyMVar
    let destinos = take usuarios (cycle (cursos alvos))
        tentar (sessao, curso) = do
            readMVar largada
            let corpo = [("courseId", curso), ("semester", "2027.2")]
            fst <$> pedir gerente sessao "trocar matrícula" (base <> "/CreateTransfer?enrollmentId=" <> B.unpack matricula)
                (urlEncodedBody corpo) esperaRedirecionamento
    -- Todos esperam a largada; ela é dada depois que as threads já estão prontas.
    (resultados, ()) <- concurrently
        (forConcurrently (zip sessoes destinos) tentar)
        (threadDelay 300000 >> putMVar largada ())
    let aceitas = length (filter sucesso resultados)
    printf "Matrícula disputada: %s\n" (B.unpack matricula)
    printf "%d pedidos simultâneos de troca: %d aceitos, %d recusados (o correto é 1 aceito)\n"
        usuarios aceitas (usuarios - aceitas)
    relatorio usuarios (maximum (map segundos resultados)) resultados

entrar :: Manager -> String -> IO CookieJar
entrar gerente base = do
    email <- maybe "admin@escola.com" B.pack <$> lookupEnv "ESTRESSE_EMAIL"
    senha <- maybe "admin123" B.pack <$> lookupEnv "ESTRESSE_SENHA"
    pedido <- parseRequest (base <> "/CreateSession")
    let requisicao = (urlEncodedBody [("email", email), ("password", senha)] pedido) { redirectCount = 0 }
    resposta <- httpLbs requisicao gerente
    let destino = lookup "Location" (responseHeaders resposta)
    unless (maybe False (\local -> not ("NewSession" `B.isInfixOf` local)) destino) do
        putStrLn ("Login falhou (redirecionou para " <> show destino <> "). Confira ESTRESSE_EMAIL e ESTRESSE_SENHA.")
        exitFailure
    pure (responseCookieJar resposta)

-- | Lê das próprias páginas os ids que os cenários vão usar.
descobrirAlvos :: Manager -> String -> CookieJar -> IO Alvos
descobrirAlvos gerente base sessao = do
    paginaDeAlunos <- corpoDe "/Students"
    paginaDeCursos <- corpoDe "/Courses"
    paginaDeNotas <- corpoDe "/NewGrade"
    let alvos = Alvos
            { alunos = idsDepoisDe "studentId=" paginaDeAlunos
            , cursos = idsDepoisDe "courseId=" paginaDeCursos
            , matriculas = idsDepoisDe "option value=\"" paginaDeNotas
            }
    printf "Alvos: %d alunos, %d cursos, %d matrículas ativas\n" (length (alunos alvos)) (length (cursos alvos)) (length (matriculas alvos))
    pure alvos
  where
    corpoDe caminho = do
        pedido <- parseRequest (base <> caminho)
        BL.toStrict . responseBody <$> httpLbs pedido { cookieJar = Just sessao } gerente

idsDepoisDe :: B.ByteString -> B.ByteString -> [B.ByteString]
idsDepoisDe marca texto = Map.keys (Map.fromList [(uuid, ()) | uuid <- encontrar texto])
  where
    encontrar resto = case B.breakSubstring marca resto of
        (_, depois)
            | B.null depois -> []
            | otherwise ->
                let candidato = B.take 36 (B.drop (B.length marca) depois)
                    seguinte = B.drop (B.length marca) depois
                in [candidato | ehUuid candidato] <> encontrar seguinte
    ehUuid candidato = B.length candidato == 36 && B.count '-' candidato == 4

esperaOk, esperaRedirecionamento :: Int -> Bool
esperaOk codigo = codigo == 200
esperaRedirecionamento codigo = codigo == 302 || codigo == 303

pedir :: Manager -> CookieJar -> String -> String -> (Request -> Request) -> (Int -> Bool) -> IO (Medida, CookieJar)
pedir gerente sessao nome url ajustar aceitavel = do
    pedido <- parseRequest url
    let requisicao = (ajustar pedido) { cookieJar = Just sessao, redirectCount = 0 }
    antes <- getCurrentTime
    resultado <- try (httpLbs requisicao gerente)
    depois <- getCurrentTime
    let tempo = realToFrac (diffUTCTime depois antes)
    pure case resultado of
        Left (_ :: SomeException) -> (Medida nome tempo False, sessao)
        Right resposta ->
            (Medida nome tempo (aceitavel (statusCode (responseStatus resposta))), responseCookieJar resposta)

escolher :: [a] -> IO a
escolher [] = error "Nenhum alvo encontrado: o banco do estresse foi preparado?"
escolher itens = (itens !!) <$> randomRIO (0, length itens - 1)

relatorio :: Int -> Double -> [Medida] -> IO ()
relatorio usuarios duracao medidas = do
    let porRota = Map.fromListWith (<>) [(rota medida, [medida]) | medida <- medidas]
        total = length medidas
        erros = length (filter (not . sucesso) medidas)
    printf "\n%d usuários simultâneos, %.1f s, %d requisições, %.1f req/s, %d erros (%.1f%%)\n\n"
        usuarios duracao total (fromIntegral total / duracao :: Double) erros (100 * fromIntegral erros / max 1 (fromIntegral total) :: Double)
    printf "| Rota | Requisições | Erros | p50 (ms) | p95 (ms) | p99 (ms) | Máx (ms) |\n"
    printf "|---|---:|---:|---:|---:|---:|---:|\n"
    forM_ (Map.toList porRota) \(nome, daRota) -> do
        let tempos = sort (map ((* 1000) . segundos) daRota)
        printf "| %s | %d | %d | %.0f | %.0f | %.0f | %.0f |\n"
            nome (length daRota) (length (filter (not . sucesso) daRota))
            (percentil 50 tempos) (percentil 95 tempos) (percentil 99 tempos) (last tempos)

percentil :: Double -> [Double] -> Double
percentil p tempos = tempos !! min (length tempos - 1) (floor (p / 100 * fromIntegral (length tempos)))
