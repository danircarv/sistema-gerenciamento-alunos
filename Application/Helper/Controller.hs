module Application.Helper.Controller
    ( validarCom
    , validarUnico
    , traduzirFalhas
    , carregarMatriculas
    , carregarAlunos
    , semestresSugeridos
    , module Application.Domain.Types
    , module Application.Domain.Validacao
    , module Application.Domain.Media
    , module Application.Domain.Conversao
    , module Application.Domain.Acesso
    , module Application.Domain.Relatorio
    , module Application.Domain.Cpf
    , module Application.Domain.Criptografia
    , module Application.Domain.Configuracao
    , module Application.Domain.Colecoes
    , module Application.Domain.Semestres
    , module Application.Domain.Painel
    , module Application.Domain.PipelineMatricula
    , module Application.Domain.Erros
    , module Application.Operacoes
    ) where

import IHP.ControllerPrelude
import Generated.Types
import Data.Time.Clock (utctDay)
import IHP.Hasql.FromRow (FromRowHasql)
import Hasql.Implicits.Encoders (DefaultParamEncoder)
import Application.Domain.Types
import Application.Domain.Validacao
import Application.Domain.Media
import Application.Domain.Conversao
import Application.Domain.Acesso
import Application.Domain.Relatorio
import Application.Domain.Cpf
import Application.Domain.Criptografia
import Application.Domain.Configuracao
import Application.Domain.Colecoes
import Application.Domain.Semestres
import Application.Domain.Painel
import Application.Domain.PipelineMatricula
import Application.Domain.Erros
import Application.Operacoes

validarCom :: (valor -> Either ErroValidacao resultado) -> valor -> ValidatorResult
validarCom validar valor = case validar valor of
    Right _ -> Success
    Left erro -> Failure (mensagemErro erro)

-- | Checa no banco se o valor já existe, mas só quando o campo passou nas outras
-- validações. 'withCustomErrorMessageIO' troca qualquer erro do campo pela mensagem
-- dada, então sem esta guarda um e-mail mal formatado apareceria como "já cadastrado".
validarUnico
    :: ( salvo ~ NormalizeModel record
       , ?modelContext :: ModelContext
       , FromRowHasql salvo
       , KnownSymbol campo
       , HasField campo record valor
       , HasField campo salvo valor
       , KnownSymbol (GetTableName salvo)
       , DefaultParamEncoder valor
       , EqOrIsOperator valor
       , HasField "meta" record MetaBag
       , SetField "meta" record MetaBag
       , HasField "id" salvo idSalvo
       , HasField "id" record idSalvo
       , Eq idSalvo
       , GetModelByTableName (GetTableName salvo) ~ salvo
       , Table salvo
       )
    => Proxy campo -> Text -> record -> IO record
validarUnico campo mensagem record = case getValidationFailure campo record of
    Just _ -> pure record
    Nothing -> withCustomErrorMessageIO mensagem validateIsUnique campo record

traduzirFalhas :: (HasField "meta" record MetaBag, SetField "meta" record MetaBag) => record -> record
traduzirFalhas record = record |> set #meta record.meta { annotations = map traduzir record.meta.annotations }
  where
    traduzir (campo, TextViolation mensagem) = (campo, TextViolation (traduzirMensagemDoFormulario mensagem))
    traduzir anotacao = anotacao

carregarMatriculas :: (?modelContext :: ModelContext) => IO [Matricula]
carregarMatriculas = do
    students <- query @Student |> fetch
    courses <- query @Course |> fetch
    enrollments <- query @Enrollment |> fetch
    grades <- query @Grade |> fetch
    pure (montarMatriculas students courses enrollments grades)

carregarAlunos :: (?modelContext :: ModelContext) => IO [Aluno]
carregarAlunos = map alunoDeStudent <$> (query @Student |> orderBy #name |> fetch)

semestresSugeridos :: IO [Text]
semestresSugeridos = proximosSemestres 4 . semestreDaData . utctDay <$> getCurrentTime
