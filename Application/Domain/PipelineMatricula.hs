module Application.Domain.PipelineMatricula
    ( PedidoMatricula (..)
    , ErroMatricula (..)
    , Etapa
    , validarFormatoDoSemestre
    , verificarDuplicidade
    , verificarLimite
    , processarMatricula
    , mensagemErroMatricula
    ) where

import IHP.Prelude
import Application.Domain.Types
import Application.Domain.Validacao (validarSemestre, mensagemErro)

data PedidoMatricula curso = PedidoMatricula
    { cursoPedido :: curso
    , semestrePedido :: Text
    } deriving (Eq, Show)

data ErroMatricula
    = FormatoInvalido ErroValidacao
    | JaMatriculado
    | LimiteDoSemestre Int
    deriving (Eq, Show)

-- | Uma etapa recebe o pedido e duas continuações: a de erro e a que segue o fluxo.
type Etapa curso r = PedidoMatricula curso -> (ErroMatricula -> r) -> (PedidoMatricula curso -> r) -> r

validarFormatoDoSemestre :: Etapa curso r
validarFormatoDoSemestre pedido falhar continuar = case validarSemestre pedido.semestrePedido of
    Left erro -> falhar (FormatoInvalido erro)
    Right semestre -> continuar pedido { semestrePedido = semestre }

verificarDuplicidade :: Eq curso => [PedidoMatricula curso] -> Etapa curso r
verificarDuplicidade existentes pedido falhar continuar
    | pedido `elem` existentes = falhar JaMatriculado
    | otherwise = continuar pedido

verificarLimite :: Int -> [PedidoMatricula curso] -> Etapa curso r
verificarLimite limite existentes pedido falhar continuar
    | length doMesmoSemestre >= limite = falhar (LimiteDoSemestre limite)
    | otherwise = continuar pedido
  where
    doMesmoSemestre = filter (\existente -> existente.semestrePedido == pedido.semestrePedido) existentes

processarMatricula :: Eq curso => Int -> [PedidoMatricula curso] -> Etapa curso r
processarMatricula limite existentes pedido falhar concluir =
    validarFormatoDoSemestre pedido falhar \formatado ->
        verificarDuplicidade existentes formatado falhar \inedito ->
            verificarLimite limite existentes inedito falhar concluir

mensagemErroMatricula :: ErroMatricula -> Text
mensagemErroMatricula (FormatoInvalido erro) = mensagemErro erro
mensagemErroMatricula JaMatriculado = "Este aluno já está matriculado neste curso neste semestre"
mensagemErroMatricula (LimiteDoSemestre limite) =
    "O aluno já tem " <> tshow limite <> " matrículas neste semestre, o limite configurado"
