module Application.Domain.Paginacao
    ( Pagina (..)
    , paginaDe
    , deslocamento
    , temAnterior
    , temProxima
    ) where

import IHP.Prelude

data Pagina = Pagina
    { paginaAtual :: Int
    , totalDePaginas :: Int
    , itensPorPagina :: Int
    , totalDeItens :: Int
    } deriving (Eq, Show)

-- | Ajusta a página pedida ao intervalo existente: página 0, negativa ou além da
-- última vira a primeira ou a última.
paginaDe :: Int -> Int -> Int -> Pagina
paginaDe itensPorPagina totalDeItens pedida = Pagina { paginaAtual, totalDePaginas, itensPorPagina, totalDeItens }
  where
    totalDePaginas = max 1 ((totalDeItens + itensPorPagina - 1) `div` itensPorPagina)
    paginaAtual = min totalDePaginas (max 1 pedida)

deslocamento :: Pagina -> Int
deslocamento Pagina { paginaAtual, itensPorPagina } = (paginaAtual - 1) * itensPorPagina

temAnterior, temProxima :: Pagina -> Bool
temAnterior pagina = pagina.paginaAtual > 1
temProxima pagina = pagina.paginaAtual < pagina.totalDePaginas
