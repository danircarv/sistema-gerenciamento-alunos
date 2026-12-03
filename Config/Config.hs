module Config where

import IHP.Prelude
import IHP.Environment
import IHP.EnvVar
import IHP.FrameworkConfig
import IHP.LoginSupport.Middleware
import Generated.Types
import Web.Types ()
import Application.Domain.Configuracao (configuracaoPadrao)
import Application.Domain.Criptografia (ChaveDeCriptografia, lerChave)
import Application.Operacoes (indexarCpfsAntigos)
import IHP.ModelSupport (ModelContext)
import qualified Control.Exception as Exception

config :: ConfigBuilder
config = do
    option $ AuthMiddleware (authMiddleware @User)
    option configuracaoPadrao
    ambiente <- envOrDefault "IHP_ENV" ("Development" :: Text)
    chaveEmBase64 <- envOrNothing "APP_CHAVE_CRIPTOGRAFIA"
    case escolherChave ambiente chaveEmBase64 of
        Left erro -> error (cs ("APP_CHAVE_CRIPTOGRAFIA: " <> erro))
        Right chave -> do
            option chave
            addInitializer (avisarCpfsRepetidos chave)

-- | Na subida, indexa os CPFs antigos e avisa no log os alunos que ficaram com
-- CPF repetido. Uma falha aqui (banco sem a coluna, por exemplo) só vira aviso.
avisarCpfsRepetidos :: (?modelContext :: ModelContext) => ChaveDeCriptografia -> IO ()
avisarCpfsRepetidos chave = do
    resultado <- Exception.try (indexarCpfsAntigos chave)
    case resultado of
        Left (erro :: Exception.SomeException) -> putStrLn ("Não foi possível indexar os CPFs: " <> tshow erro)
        Right repetidos -> forM_ repetidos \aluno ->
            putStrLn ("CPF repetido, corrija o cadastro: " <> aluno.name <> " (" <> tshow aluno.id <> ")")

escolherChave :: Text -> Maybe Text -> Either Text ChaveDeCriptografia
escolherChave _ (Just base64) = lerChave base64
escolherChave "Production" Nothing = Left "defina a variável com 32 bytes em base64 antes de subir em produção"
escolherChave _ Nothing = lerChave chaveDeDesenvolvimento

-- | Só para desenvolvimento local. Em produção a chave vem obrigatoriamente do ambiente.
chaveDeDesenvolvimento :: Text
chaveDeDesenvolvimento = "RBpYSXuyVPOkxYzhQNsC/8kc34Dk/OgNUefPU7r7Oik="
