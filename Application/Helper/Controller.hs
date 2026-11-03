{-# LANGUAGE PackageImports #-}
module Application.Helper.Controller
    ( validarCom
    , validarUnico
    , carregarMatriculas
    , cifrarCampo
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
    ) where

import IHP.ControllerPrelude
import Generated.Types
import "crypton" Crypto.Random (getRandomBytes)
import Data.Time.Clock (utctDay)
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

validarCom :: (valor -> Either ErroValidacao resultado) -> valor -> ValidatorResult
validarCom validar valor = case validar valor of
    Right _ -> Success
    Left erro -> Failure (mensagemErro erro)

-- | Checa no banco se o valor já existe, mas só quando o campo passou nas outras
-- validações. 'withCustomErrorMessageIO' troca qualquer erro do campo pela mensagem
-- dada, então sem esta guarda um e-mail mal formatado apareceria como "já cadastrado".
validarUnico campo mensagem record = case getValidationFailure campo record of
    Just _ -> pure record
    Nothing -> withCustomErrorMessageIO mensagem validateIsUnique campo record

carregarMatriculas :: (?modelContext :: ModelContext) => IO [Matricula]
carregarMatriculas = do
    students <- query @Student |> fetch
    courses <- query @Course |> fetch
    enrollments <- query @Enrollment |> fetch
    grades <- query @Grade |> fetch
    pure (montarMatriculas students courses enrollments grades)

cifrarCampo :: ChaveDeCriptografia -> Text -> IO Text
cifrarCampo chave texto = do
    nonce <- getRandomBytes tamanhoDoNonce
    maybe (error "Falha ao cifrar: nonce ou chave com tamanho inválido") pure (cifrarComNonce chave nonce texto)

semestresSugeridos :: IO [Text]
semestresSugeridos = proximosSemestres 4 . semestreDaData . utctDay <$> getCurrentTime
