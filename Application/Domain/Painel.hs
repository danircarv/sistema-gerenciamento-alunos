module Application.Domain.Painel
    ( Filtros (..)
    , semFiltros
    , lerFiltros
    , codigoSituacao
    , lerSituacao
    , aplicarFiltros
    , Posicao (..)
    , ranking
    , Painel (..)
    , montarPainel
    ) where

import IHP.Prelude
import Control.Monad (filterM, zipWithM)
import Data.Containers.ListUtils (nubOrd)
import Data.List (sortOn)
import Data.Ord (Down (..))
import Application.Domain.Types
import Application.Domain.Validacao (textoOpcional, validarSemestre)
import Application.Domain.Media
import Application.Domain.Relatorio
import Application.Domain.Colecoes
import Application.Domain.Configuracao
import Application.Domain.Semestres

data Filtros = Filtros
    { filtroCurso :: Maybe Text
    , filtroSemestre :: Maybe Text
    , filtroSituacao :: Maybe Situacao
    } deriving (Eq, Show)

semFiltros :: Filtros
semFiltros = Filtros Nothing Nothing Nothing

lerFiltros :: Maybe Text -> Maybe Text -> Maybe Text -> Filtros
lerFiltros curso semestre situacao = Filtros
    { filtroCurso = textoOpcional curso
    , filtroSemestre = textoOpcional semestre >>= either (const Nothing) Just . validarSemestre
    , filtroSituacao = textoOpcional situacao >>= lerSituacao
    }

codigoSituacao :: Situacao -> Text
codigoSituacao Aprovado = "aprovado"
codigoSituacao Recuperacao = "recuperacao"
codigoSituacao Reprovado = "reprovado"
codigoSituacao SemNotas = "sem-notas"

lerSituacao :: Text -> Maybe Situacao
lerSituacao codigo = find ((== codigo) . codigoSituacao) [minBound .. maxBound]

aplicarFiltros :: Filtros -> [Matricula] -> Reader Configuracao [Matricula]
aplicarFiltros Filtros { filtroCurso, filtroSemestre, filtroSituacao } matriculas =
    filterM naSituacaoPedida (filter doSemestre (filter doCurso matriculas))
  where
    doCurso matricula = maybe True (== matricula.curso.codigoCurso) filtroCurso
    doSemestre matricula = maybe True (== matricula.semestre) filtroSemestre
    naSituacaoPedida matricula = case filtroSituacao of
        Nothing -> pure True
        Just situacao -> (== situacao) <$> situacaoConfigurada matricula

data Posicao = Posicao
    { colocacao :: Int
    , matriculaDaPosicao :: Matricula
    , mediaDaPosicao :: Double
    , situacaoDaPosicao :: Situacao
    } deriving (Eq, Show)

-- | Só as primeiras posições são classificadas: 'take' consome a lista ordenada
-- de forma preguiçosa e as colocações vêm da lista infinita [1 ..].
ranking :: [Matricula] -> Reader Configuracao [Posicao]
ranking matriculas = do
    limite <- asks posicoesNoRanking
    zipWithM posicionar [1 ..] (take limite ordenadas)
  where
    ordenadas = sortOn (Down . snd) [(matricula, media) | matricula <- matriculas, Just media <- [mediaDaMatricula matricula]]
    posicionar colocacao (matricula, media) = do
        situacao <- classificarConfigurado (Just media)
        pure Posicao { colocacao, matriculaDaPosicao = matricula, mediaDaPosicao = media, situacaoDaPosicao = situacao }

data Painel = Painel
    { filtradas :: [Matricula]
    , porSituacao :: PorSituacao [Matricula]
    , contagem :: PorSituacao Int
    , posicoes :: [Posicao]
    , resumos :: [ResumoCurso]
    , semestres :: [Text]
    , alunosNoFiltro :: Int
    } deriving (Eq, Show)

montarPainel :: [Curso] -> Filtros -> [Matricula] -> Reader Configuracao Painel
montarPainel cursos filtros todas = do
    filtradas <- aplicarFiltros filtros todas
    situacoes <- mapM situacaoConfigurada filtradas
    let grupos = fmap (map fst) (agruparPor snd (zip filtradas situacoes))
    posicoes <- ranking filtradas
    pure Painel
        { filtradas
        , porSituacao = grupos
        , contagem = fmap length grupos
        , posicoes
        , resumos = resumoPorCurso cursosDoFiltro filtradas
        , semestres = semestresDistintos todas
        , alunosNoFiltro = length (nubOrd [matricula.aluno.ra | matricula <- filtradas])
        }
  where
    cursosDoFiltro = maybe cursos (\codigo -> filter ((== codigo) . codigoCurso) cursos) filtros.filtroCurso
