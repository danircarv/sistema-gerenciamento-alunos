{-# LANGUAGE OverloadedStrings, NamedFieldPuns, ScopedTypeVariables, BlockArguments #-}
-- | Gerador de carga em Haskell para o teste de stress.
--
-- Abre N conexões concorrentes (threads leves do GHC) que repetem requisições
-- GET durante um tempo fixo, mede a latência de cada uma e no fim imprime vazão,
-- códigos de status e percentis. Sai com código 1 se a rodada passar dos limites,
-- então também serve como portão automático.
--
-- Uso (dentro do `devenv shell`, com o app em `devenv up`):
--
-- > runghc Stress/Carga.hs --url http://localhost:8000/Saude --conexoes 50 --duracao 30
-- > runghc Stress/Carga.hs --url http://localhost:8000/Students --cookie "SESSION=..." --max-p99 800
module Main (main) where

import Prelude
import Control.Concurrent.Async (replicateConcurrently)
import qualified Control.Exception as Exception
import Data.IORef (modifyIORef', newIORef, readIORef)
import qualified Data.ByteString.Char8 as ByteString
import qualified Data.Text as Text
import qualified Data.Text.IO as TextIO
import GHC.Clock (getMonotonicTime)
import Network.HTTP.Client
import Network.HTTP.Types.Status (statusCode)
import System.Environment (getArgs)
import System.Exit (exitFailure)
import System.IO (hPutStrLn, hSetEncoding, stderr, stdout, utf8)
import Text.Read (readMaybe)
import Stress.Estatistica

data Opcoes = Opcoes
    { url :: String
    , conexoes :: Int
    , duracaoSegundos :: Double
    , cookie :: Maybe String
    , limites :: Limites
    } deriving (Show)

opcoesPadrao :: Opcoes
opcoesPadrao = Opcoes
    { url = "http://localhost:8000/Saude"
    , conexoes = 50
    , duracaoSegundos = 30
    , cookie = Nothing
    , limites = limitesPadrao
    }

-- | Lê os argumentos no formato @--nome valor@. Um nome desconhecido ou um
-- número inválido para a execução com uma mensagem, em vez de usar um padrão às cegas.
lerOpcoes :: [String] -> Either String Opcoes
lerOpcoes = go opcoesPadrao
  where
    go opcoes [] = Right opcoes
    go opcoes ("--url" : valor : resto) = go opcoes { url = valor } resto
    go opcoes ("--cookie" : valor : resto) = go opcoes { cookie = Just valor } resto
    go opcoes ("--conexoes" : valor : resto) = numero "--conexoes" valor >>= \n -> go opcoes { conexoes = n } resto
    go opcoes ("--duracao" : valor : resto) = numero "--duracao" valor >>= \s -> go opcoes { duracaoSegundos = s } resto
    go opcoes ("--max-falhas" : valor : resto) = numero "--max-falhas" valor >>= \f ->
        go opcoes { limites = (limites opcoes) { maximoDeFalhas = f / 100 } } resto
    go opcoes ("--max-p99" : valor : resto) = numero "--max-p99" valor >>= \p ->
        go opcoes { limites = (limites opcoes) { maximoP99Ms = p } } resto
    go _ (outro : _) = Left ("argumento desconhecido ou sem valor: " <> outro)
    numero :: Read a => String -> String -> Either String a
    numero nome valor = maybe (Left (nome <> " espera um número, recebeu " <> show valor)) Right (readMaybe valor)

main :: IO ()
main = do
    mapM_ (`hSetEncoding` utf8) [stdout, stderr]
    argumentos <- getArgs
    opcoes@Opcoes { url, conexoes, duracaoSegundos, limites } <- either falharCom pure (lerOpcoes argumentos)
    gerenciador <- newManager defaultManagerSettings
        { managerConnCount = conexoes
        , managerResponseTimeout = responseTimeoutMicro 10000000
        }
    base <- parseRequest url
    let requisicao = base { requestHeaders = [("Cookie", ByteString.pack valor) | Just valor <- [cookie opcoes]] }
    putStrLn ("Carga: " <> show conexoes <> " conexões por " <> show duracaoSegundos <> " s em " <> url)
    inicio <- getMonotonicTime
    let prazo = inicio + duracaoSegundos
    porTrabalhador <- replicateConcurrently conexoes (trabalhador gerenciador requisicao prazo)
    fim <- getMonotonicTime
    let resumo = resumir (fim - inicio) (concat porTrabalhador)
    TextIO.putStr (formatarResumo resumo)
    case avaliar limites resumo of
        Right () -> putStrLn "Resultado: APROVADO"
        Left motivos -> do
            putStrLn "Resultado: REPROVADO"
            mapM_ (TextIO.putStrLn . ("  - " <>)) motivos
            exitFailure
  where
    falharCom mensagem = hPutStrLn stderr mensagem >> exitFailure

-- | Repete a requisição até o prazo. Cada resposta é lida por completo, para
-- medir o tempo até o último byte, e falhas de rede viram 'FalhaDeConexao'
-- em vez de derrubar a thread.
trabalhador :: Manager -> Request -> Double -> IO [Medicao]
trabalhador gerenciador requisicao prazo = do
    medicoes <- newIORef []
    let repetir = do
            agora <- getMonotonicTime
            if agora >= prazo
                then pure ()
                else do
                    resultado <- Exception.try (withResponse requisicao gerenciador \resposta -> do
                        _ <- brConsume (responseBody resposta)
                        pure (statusCode (responseStatus resposta)))
                    depois <- getMonotonicTime
                    let medicao = Medicao
                            { latenciaMs = (depois - agora) * 1000
                            , resultado = either (\(erro :: HttpException) -> FalhaDeConexao (Text.pack (resumirErro erro))) RespostaHttp resultado
                            }
                    modifyIORef' medicoes (medicao :)
                    repetir
    repetir
    readIORef medicoes
  where
    resumirErro erro = take 120 (show erro)
