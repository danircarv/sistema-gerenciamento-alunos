module Application.Domain.PipelineMatricula
    ( PedidoMatricula (..)
    , ErroMatricula (..)
    , Etapa
    , validarFormatoDoSemestre
    , verificarDuplicidade
    , verificarLimite
    , processarMatricula
    , exigirAtiva
    , mensagemErroMatricula
    ) where

import IHP.Prelude
import Generated.Enums (EnrollmentStatus (..))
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
    | MatriculaEncerrada
    deriving (Eq, Show)

-- | Uma etapa recebe o pedido e duas continuações: a de erro e a que segue o fluxo.
type Etapa curso r = PedidoMatricula curso -> (ErroMatricula -> r) -> (PedidoMatricula curso -> r) -> r

validarFormatoDoSemestre :: Etapa curso r
validarFormatoDoSemestre pedido falhar continuar = case validarSemestre pedido.semestrePedido of
    Left erro -> falhar (FormatoInvalido erro)
    Right semestre -> continuar pedido { semestrePedido = semestre }

-- | Compara com todas as matrículas do aluno, inclusive as encerradas: o banco
-- não aceita repetir aluno, curso e semestre.
verificarDuplicidade :: Eq curso => [PedidoMatricula curso] -> Etapa curso r
verificarDuplicidade todas pedido falhar continuar
    | pedido `elem` todas = falhar JaMatriculado
    | otherwise = continuar pedido

-- | Conta só as matrículas ativas: as encerradas ficam no histórico e não ocupam vaga.
verificarLimite :: Int -> [PedidoMatricula curso] -> Etapa curso r
verificarLimite limite ativas pedido falhar continuar
    | length doMesmoSemestre >= limite = falhar (LimiteDoSemestre limite)
    | otherwise = continuar pedido
  where
    doMesmoSemestre = filter (\ativa -> ativa.semestrePedido == pedido.semestrePedido) ativas

processarMatricula :: Eq curso => Int -> [PedidoMatricula curso] -> [PedidoMatricula curso] -> Etapa curso r
processarMatricula limite ativas todas pedido falhar concluir =
    validarFormatoDoSemestre pedido falhar \formatado ->
        verificarDuplicidade todas formatado falhar \inedito ->
            verificarLimite limite ativas inedito falhar concluir

exigirAtiva :: EnrollmentStatus -> Either ErroMatricula ()
exigirAtiva Ativa = Right ()
exigirAtiva Encerrada = Left MatriculaEncerrada

mensagemErroMatricula :: ErroMatricula -> Text
mensagemErroMatricula (FormatoInvalido erro) = mensagemErro erro
mensagemErroMatricula JaMatriculado = "Este aluno já tem matrícula neste curso neste semestre"
mensagemErroMatricula (LimiteDoSemestre limite) =
    "O aluno já tem " <> tshow limite <> " matrículas ativas neste semestre, o limite configurado"
mensagemErroMatricula MatriculaEncerrada =
    "Esta matrícula está encerrada e fica só no histórico. Use a matrícula nova."
