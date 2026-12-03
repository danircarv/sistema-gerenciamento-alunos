{-# LANGUAGE OverloadedStrings, NamedFieldPuns #-}
-- | Parte pura do teste de stress: resume as medições e decide se a rodada
-- passou nos limites. Não depende de rede, por isso é testada em Test/Main.hs.
module Stress.Estatistica
    ( Resultado (..)
    , Medicao (..)
    , Resumo (..)
    , Limites (..)
    , limitesPadrao
    , ehSucesso
    , percentil
    , resumir
    , avaliar
    , formatarResumo
    ) where

import Prelude
import Data.List (sort)
import qualified Data.Map.Strict as Map
import Data.Text (Text)
import qualified Data.Text as Text
import Numeric (showFFloat)

-- | O que aconteceu com uma requisição.
data Resultado
    = RespostaHttp Int -- ^ Código de status recebido
    | FalhaDeConexao Text -- ^ Timeout, conexão recusada, etc.
    deriving (Eq, Show)

data Medicao = Medicao
    { latenciaMs :: Double
    , resultado :: Resultado
    } deriving (Eq, Show)

data Resumo = Resumo
    { totalDeRequisicoes :: Int
    , requisicoesPorSegundo :: Double
    , sucessos :: Int
    , falhas :: Int
    , taxaDeFalhas :: Double -- ^ Entre 0 e 1
    , porStatus :: Map.Map Int Int
    , latenciaMedia :: Maybe Double
    , p50 :: Maybe Double
    , p90 :: Maybe Double
    , p99 :: Maybe Double
    , latenciaMaxima :: Maybe Double
    } deriving (Eq, Show)

-- | Critério de aprovação da rodada.
data Limites = Limites
    { maximoDeFalhas :: Double -- ^ Fração aceitável de falhas, entre 0 e 1
    , maximoP99Ms :: Double
    } deriving (Eq, Show)

limitesPadrao :: Limites
limitesPadrao = Limites { maximoDeFalhas = 0.01, maximoP99Ms = 500 }

-- | Sucesso é qualquer 2xx ou 3xx. 4xx, 5xx e falhas de conexão contam como falha.
ehSucesso :: Resultado -> Bool
ehSucesso (RespostaHttp status) = status >= 200 && status < 400
ehSucesso (FalhaDeConexao _) = False

-- | Percentil pelo método do posto mais próximo: o menor valor que deixa pelo
-- menos @p@% das amostras abaixo ou iguais a ele.
percentil :: Double -> [Double] -> Maybe Double
percentil _ [] = Nothing
percentil p amostras = Just (ordenadas !! indice)
  where
    ordenadas = sort amostras
    quantidade = length ordenadas
    posto = ceiling (p / 100 * fromIntegral quantidade) :: Int
    indice = max 0 (min (quantidade - 1) (posto - 1))

resumir :: Double -> [Medicao] -> Resumo
resumir segundos medicoes = Resumo
    { totalDeRequisicoes = total
    , requisicoesPorSegundo = if segundos > 0 then fromIntegral total / segundos else 0
    , sucessos = quantosSucessos
    , falhas = total - quantosSucessos
    , taxaDeFalhas = if total == 0 then 0 else fromIntegral (total - quantosSucessos) / fromIntegral total
    , porStatus = Map.fromListWith (+) [(status, 1) | Medicao { resultado = RespostaHttp status } <- medicoes]
    , latenciaMedia = if null latencias then Nothing else Just (sum latencias / fromIntegral (length latencias))
    , p50 = percentil 50 latencias
    , p90 = percentil 90 latencias
    , p99 = percentil 99 latencias
    , latenciaMaxima = if null latencias then Nothing else Just (maximum latencias)
    }
  where
    total = length medicoes
    quantosSucessos = length (filter (ehSucesso . resultado) medicoes)
    latencias = map latenciaMs medicoes

-- | 'Right' quando a rodada respeita os limites; 'Left' com cada motivo de reprovação.
avaliar :: Limites -> Resumo -> Either [Text] ()
avaliar Limites { maximoDeFalhas, maximoP99Ms } resumo
    | null motivos = Right ()
    | otherwise = Left motivos
  where
    motivos = concat
        [ [ "nenhuma requisição foi feita" | totalDeRequisicoes resumo == 0 ]
        , [ "taxa de falhas " <> percentual (taxaDeFalhas resumo) <> " acima do limite " <> percentual maximoDeFalhas
          | taxaDeFalhas resumo > maximoDeFalhas ]
        , [ "p99 de " <> ms valor <> " acima do limite " <> ms maximoP99Ms
          | Just valor <- [p99 resumo], valor > maximoP99Ms ]
        ]

formatarResumo :: Resumo -> Text
formatarResumo resumo = Text.unlines
    [ "Requisições:      " <> Text.pack (show (totalDeRequisicoes resumo))
    , "Vazão:            " <> decimal (requisicoesPorSegundo resumo) <> " req/s"
    , "Sucessos/falhas:  " <> Text.pack (show (sucessos resumo)) <> " / " <> Text.pack (show (falhas resumo))
        <> " (" <> percentual (taxaDeFalhas resumo) <> " de falhas)"
    , "Status HTTP:      " <> statusEmTexto
    , "Latência média:   " <> talvez ms (latenciaMedia resumo)
    , "p50 / p90 / p99:  " <> talvez ms (p50 resumo) <> " / " <> talvez ms (p90 resumo) <> " / " <> talvez ms (p99 resumo)
    , "Latência máxima:  " <> talvez ms (latenciaMaxima resumo)
    ]
  where
    statusEmTexto
        | Map.null (porStatus resumo) = "—"
        | otherwise = Text.intercalate ", " [Text.pack (show status) <> ": " <> Text.pack (show n) | (status, n) <- Map.toList (porStatus resumo)]
    talvez = maybe "—"

decimal :: Double -> Text
decimal valor = Text.pack (showFFloat (Just 1) valor "")

ms :: Double -> Text
ms valor = decimal valor <> " ms"

percentual :: Double -> Text
percentual fracao = Text.pack (showFFloat (Just 2) (fracao * 100) "") <> "%"
