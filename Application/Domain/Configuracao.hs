module Application.Domain.Configuracao
    ( Configuracao (..)
    , configuracaoPadrao
    , classificarConfigurado
    , situacaoConfigurada
    , Reader
    , runReader
    , asks
    ) where

import IHP.Prelude
import Control.Monad.Reader (Reader, asks, runReader)
import Application.Domain.Types
import Application.Domain.Media

data Configuracao = Configuracao
    { notaDeAprovacao :: Double
    , notaDeRecuperacao :: Double
    , posicoesNoRanking :: Int
    , matriculasPorSemestre :: Int
    } deriving (Eq, Show)

configuracaoPadrao :: Configuracao
configuracaoPadrao = Configuracao
    { notaDeAprovacao = corteAprovacao
    , notaDeRecuperacao = corteRecuperacao
    , posicoesNoRanking = 5
    , matriculasPorSemestre = 6
    }

classificarConfigurado :: Maybe Double -> Reader Configuracao Situacao
classificarConfigurado media = do
    aprovacao <- asks notaDeAprovacao
    recuperacao <- asks notaDeRecuperacao
    pure (classificarCom aprovacao recuperacao media)

situacaoConfigurada :: Matricula -> Reader Configuracao Situacao
situacaoConfigurada = classificarConfigurado . mediaDaMatricula
