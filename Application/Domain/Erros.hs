module Application.Domain.Erros
    ( ErroAplicacao (..)
    , Gravidade (..)
    , gravidadeDoErro
    , mensagemDoErro
    , erroDoBanco
    , restricaoViolada
    , mensagemDaRestricao
    , traduzirMensagemDoFormulario
    ) where

import IHP.Prelude
import qualified Data.Text as Text
import Application.Domain.Types
import Application.Domain.Validacao (mensagemErro)
import Application.Domain.PipelineMatricula (ErroMatricula, mensagemErroMatricula)
import Application.Domain.Exclusao (ErroExclusao, mensagemErroExclusao)

-- | Todo erro que uma operação da aplicação pode devolver. Os controllers
-- recebem um destes em 'Left' e decidem como mostrar, sem página de erro 500.
data ErroAplicacao
    = ErroDeValidacao ErroValidacao
    | ErroDeMatricula ErroMatricula
    | ErroDeExclusao ErroExclusao
    | NaoEncontrado Text
    | RestricaoDoBanco Text
    | FalhaNoBanco Text
    | FalhaDeCriptografia
    deriving (Eq, Show)

-- | Separa o que o usuário pode corrigir do que é defeito ou indisponibilidade.
-- Só as falhas internas são registradas no log: as outras são uso normal.
data Gravidade
    = ErroDoUsuario
    | FalhaInterna
    deriving (Eq, Show)

gravidadeDoErro :: ErroAplicacao -> Gravidade
gravidadeDoErro = \case
    FalhaNoBanco _ -> FalhaInterna
    FalhaDeCriptografia -> FalhaInterna
    _ -> ErroDoUsuario

mensagemDoErro :: ErroAplicacao -> Text
mensagemDoErro = \case
    ErroDeValidacao erro -> mensagemErro erro
    ErroDeMatricula erro -> mensagemErroMatricula erro
    ErroDeExclusao erro -> mensagemErroExclusao erro
    NaoEncontrado oQue -> "Não encontrado: " <> oQue
    RestricaoDoBanco restricao -> mensagemDaRestricao restricao
    FalhaNoBanco _ -> "Não foi possível salvar agora. Tente de novo em instantes."
    FalhaDeCriptografia -> "Não foi possível proteger o dado sensível. Nada foi salvo."

-- | Converte o texto de um erro do PostgreSQL num erro da aplicação,
-- reconhecendo a restrição violada pelo nome.
erroDoBanco :: Text -> ErroAplicacao
erroDoBanco texto = maybe (FalhaNoBanco texto) RestricaoDoBanco (restricaoViolada texto)

restricaoViolada :: Text -> Maybe Text
restricaoViolada texto = find (`Text.isInfixOf` texto) (map fst mensagensDasRestricoes)

mensagemDaRestricao :: Text -> Text
mensagemDaRestricao restricao =
    fromMaybe ("O banco recusou o dado (" <> restricao <> ").") (lookup restricao mensagensDasRestricoes)

-- | Os nomes mais longos vêm antes para que um nome que contém outro seja reconhecido primeiro.
mensagensDasRestricoes :: [(Text, Text)]
mensagensDasRestricoes =
    [ ("enrollments_student_id_course_id_semester_key", "Este aluno já tem matrícula neste curso neste semestre")
    , ("enrollments_closed_when_encerrada", "Matrícula encerrada precisa da data de encerramento")
    , ("enrollments_ref_replaced_by_id", "A matrícula de destino não existe")
    , ("enrollments_semester_format", "Use o formato AAAA.S, por exemplo 2026.2")
    , ("enrollments_ref_student_id", "O aluno informado não existe")
    , ("enrollments_ref_course_id", "O curso informado não existe")
    , ("students_registration_number_format", "O RA deve ter 7 dígitos")
    , ("students_registration_number_key", "Este RA já está cadastrado")
    , ("students_email_format", "Informe um e-mail válido")
    , ("students_email_key", "Este e-mail já está cadastrado")
    , ("students_name_not_blank", "O nome é obrigatório")
    , ("courses_code_not_blank", "O código é obrigatório")
    , ("courses_name_not_blank", "O nome é obrigatório")
    , ("courses_code_key", "Este código já está cadastrado")
    , ("grades_description_not_blank", "A descrição é obrigatória")
    , ("grades_ref_enrollment_id", "A matrícula informada não existe")
    , ("grades_weight_range", "O peso deve ser maior que 0 e no máximo 10")
    , ("grades_value_range", "A nota deve estar entre 0 e 10")
    , ("users_email_key", "Este e-mail já está cadastrado")
    ]

-- | O IHP escreve em inglês os erros de leitura dos campos (número inválido,
-- campo vazio). Esta função troca essas mensagens pelas equivalentes em português.
traduzirMensagemDoFormulario :: Text -> Text
traduzirMensagemDoFormulario mensagem = fromMaybe mensagem (lookup mensagem traducoes)
  where
    traducoes =
        [ ("This field cannot be empty", "Campo obrigatório")
        , ("has to be a number with decimals", "Informe um número válido")
        , ("has to be an integer", "Informe um número inteiro")
        , ("has to be an UUID", "Selecione uma opção")
        , ("Invalid UUID", "Selecione uma opção")
        , ("Invalid value", "Valor inválido")
        , ("Empty ByteString", "Campo obrigatório")
        ]
