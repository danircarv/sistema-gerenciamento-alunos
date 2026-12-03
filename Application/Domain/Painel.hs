module Application.Domain.Painel
    ( Filtros (..)
    , semFiltros
    , lerFiltros
    , codigoSituacao
    , lerSituacao
    , DesempenhoAluno (..)
    , desempenhoDe
    , aplicarFiltros
    , Posicao (..)
    , ranking
    , Painel (..)
    , montarPainel
    ) where

import IHP.Prelude
import Data.List (sortOn)
import qualified Data.Map.Strict as Map
import Data.Maybe (mapMaybe)
import Data.Ord (Down (..))
import Application.Domain.Types
import Application.Domain.Validacao (textoOpcional, validarSemestre)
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

-- | Um aluno contado uma única vez, com a média das suas matrículas no filtro.
data DesempenhoAluno = DesempenhoAluno
    { alunoAvaliado :: Aluno
    , matriculasNoFiltro :: [Matricula]
    , mediaDoAluno :: Maybe Double
    , situacaoDoAluno :: Situacao
    } deriving (Eq, Show)

desempenhoDe :: Aluno -> [Matricula] -> Reader Configuracao DesempenhoAluno
desempenhoDe alunoAvaliado matriculasNoFiltro = do
    let mediaDoAluno = mediaGeral matriculasNoFiltro
    situacaoDoAluno <- classificarConfigurado mediaDoAluno
    pure DesempenhoAluno { .. }

-- | Sem filtro de curso ou semestre entram todos os alunos, inclusive os que
-- ainda não têm matrícula. Com filtro, só os que têm matrícula ativa nele.
aplicarFiltros :: Filtros -> [Aluno] -> [Matricula] -> Reader Configuracao [DesempenhoAluno]
aplicarFiltros Filtros { filtroCurso, filtroSemestre, filtroSituacao } alunos matriculas = do
    desempenhos <- mapM (\alunoAtual -> desempenhoDe alunoAtual (doAluno alunoAtual)) considerados
    pure (filter naSituacaoPedida desempenhos)
  where
    doFiltro = filter doSemestre (filter doCurso (matriculasAtivas matriculas))
    doCurso matricula = maybe True (== matricula.curso.codigoCurso) filtroCurso
    doSemestre matricula = maybe True (== matricula.semestre) filtroSemestre
    porAluno = Map.fromListWith (flip (<>)) [(matricula.aluno.ra, [matricula]) | matricula <- doFiltro]
    doAluno alunoAtual = Map.findWithDefault [] alunoAtual.ra porAluno
    considerados
        | isJust filtroCurso || isJust filtroSemestre = filter (\alunoAtual -> Map.member alunoAtual.ra porAluno) alunos
        | otherwise = alunos
    naSituacaoPedida desempenho = maybe True (== desempenho.situacaoDoAluno) filtroSituacao

data Posicao = Posicao
    { colocacao :: Int
    , desempenhoDaPosicao :: DesempenhoAluno
    , mediaDaPosicao :: Double
    } deriving (Eq, Show)

-- | Só as primeiras posições são montadas: 'take' consome a lista ordenada
-- de forma preguiçosa e as colocações vêm da lista infinita [1 ..].
ranking :: [DesempenhoAluno] -> Reader Configuracao [Posicao]
ranking desempenhos = do
    limite <- asks posicoesNoRanking
    pure (take limite (zipWith posicionar [1 ..] ordenados))
  where
    ordenados = sortOn (Down . snd) [(desempenho, media) | desempenho <- desempenhos, Just media <- [desempenho.mediaDoAluno]]
    posicionar colocacao (desempenhoDaPosicao, mediaDaPosicao) = Posicao { .. }

data Painel = Painel
    { desempenhos :: [DesempenhoAluno]
    , matriculasDoPainel :: [Matricula]
    , porSituacao :: PorSituacao [DesempenhoAluno]
    , contagem :: PorSituacao Int
    , posicoes :: [Posicao]
    , resumos :: [ResumoCurso]
    , semestres :: [Text]
    , mediaDosAlunos :: Maybe Double
    } deriving (Eq, Show)

montarPainel :: [Curso] -> [Aluno] -> Filtros -> [Matricula] -> Reader Configuracao Painel
montarPainel cursos alunos filtros matriculas = do
    desempenhos <- aplicarFiltros filtros alunos matriculas
    posicoes <- ranking desempenhos
    let grupos = agruparPor situacaoDoAluno desempenhos
        matriculasDoPainel = concatMap matriculasNoFiltro desempenhos
    pure Painel
        { desempenhos
        , matriculasDoPainel
        , porSituacao = grupos
        , contagem = fmap length grupos
        , posicoes
        , resumos = resumoPorCurso cursosDoFiltro matriculasDoPainel
        , semestres = semestresDistintos (matriculasAtivas matriculas)
        , mediaDosAlunos = mediaDasEstatisticas (estatisticas (mapMaybe mediaDoAluno desempenhos))
        }
  where
    cursosDoFiltro = maybe cursos (\codigo -> filter ((== codigo) . codigoCurso) cursos) filtros.filtroCurso
