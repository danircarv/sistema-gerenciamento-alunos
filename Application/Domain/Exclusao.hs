-- | Regras puras que decidem se um registro pode ser excluído.
--
-- O banco apaga em cascata (aluno → matrículas → notas). Sem estas regras,
-- excluir um curso por engano apagaria o histórico inteiro da turma sem aviso.
-- Cada regra devolve 'Left' com o motivo e quem chama decide como mostrar.
module Application.Domain.Exclusao
    ( ErroExclusao (..)
    , Vinculos (..)
    , semVinculos
    , verificarExclusaoDeAluno
    , verificarExclusaoDeCurso
    , verificarExclusaoDeMatricula
    , verificarExclusaoDeUsuario
    , mensagemErroExclusao
    ) where

import IHP.Prelude
import Generated.Enums (EnrollmentStatus (..), UserRole (..))

data ErroExclusao
    = PossuiMatriculas Text Int -- ^ O que se quer excluir e quantas matrículas o prendem
    | PossuiNotas Int
    | HistoricoProtegido
    | ProprioUsuario
    | UltimoAdministrador
    deriving (Eq, Show)

-- | Quantos registros dependem do que se quer excluir.
data Vinculos = Vinculos
    { matriculasVinculadas :: Int
    , notasVinculadas :: Int
    } deriving (Eq, Show)

semVinculos :: Vinculos
semVinculos = Vinculos { matriculasVinculadas = 0, notasVinculadas = 0 }

verificarExclusaoDeAluno :: Vinculos -> Either ErroExclusao ()
verificarExclusaoDeAluno = semMatriculas "o aluno"

verificarExclusaoDeCurso :: Vinculos -> Either ErroExclusao ()
verificarExclusaoDeCurso = semMatriculas "o curso"

semMatriculas :: Text -> Vinculos -> Either ErroExclusao ()
semMatriculas oQue Vinculos { matriculasVinculadas }
    | matriculasVinculadas > 0 = Left (PossuiMatriculas oQue matriculasVinculadas)
    | otherwise = Right ()

-- | Matrícula encerrada é histórico e nunca sai. Matrícula ativa só sai sem notas,
-- para que uma nota lançada não suma junto com uma matrícula criada por engano.
verificarExclusaoDeMatricula :: EnrollmentStatus -> Vinculos -> Either ErroExclusao ()
verificarExclusaoDeMatricula Encerrada _ = Left HistoricoProtegido
verificarExclusaoDeMatricula Ativa Vinculos { notasVinculadas }
    | notasVinculadas > 0 = Left (PossuiNotas notasVinculadas)
    | otherwise = Right ()

-- | Recebe se o alvo é o próprio usuário logado, o papel do alvo e quantos
-- administradores existem. O sistema nunca pode ficar sem administrador.
verificarExclusaoDeUsuario :: Bool -> UserRole -> Int -> Either ErroExclusao ()
verificarExclusaoDeUsuario True _ _ = Left ProprioUsuario
verificarExclusaoDeUsuario False Admin administradores
    | administradores <= 1 = Left UltimoAdministrador
verificarExclusaoDeUsuario False _ _ = Right ()

mensagemErroExclusao :: ErroExclusao -> Text
mensagemErroExclusao = \case
    PossuiMatriculas oQue quantidade ->
        "Não é possível excluir " <> oQue <> ", que tem " <> contar quantidade "matrícula" "matrículas"
            <> ". Exclua as matrículas antes."
    PossuiNotas quantidade ->
        "Esta matrícula tem " <> contar quantidade "nota lançada" "notas lançadas"
            <> ". Exclua as notas antes de excluir a matrícula."
    HistoricoProtegido -> "Matrícula encerrada faz parte do histórico e não pode ser excluída."
    ProprioUsuario -> "Você não pode excluir o próprio usuário."
    UltimoAdministrador -> "Este é o único administrador. Crie outro antes de excluí-lo."
  where
    contar 1 singular _ = "1 " <> singular
    contar n _ plural = tshow n <> " " <> plural
