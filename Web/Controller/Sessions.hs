module Web.Controller.Sessions where

import Web.Controller.Prelude
import Web.View.Sessions.New
import qualified IHP.AuthSupport.Controller.Sessions as Sessions
import qualified IHP.AuthSupport.Lockable as Lockable

instance Controller SessionsController where
    action NewSessionAction = Sessions.newSessionAction @User
    action DeleteSessionAction = Sessions.deleteSessionAction @User

    -- O mesmo fluxo do IHP (senha com hash, bloqueio após várias tentativas
    -- erradas), reescrito para mostrar as mensagens em português.
    action CreateSessionAction = do
        query @User
            |> filterWhereCaseInsensitive (#email, param @Text "email")
            |> fetchOneOrNothing
            >>= \case
                Nothing -> recusar "E-mail ou senha incorretos."
                Just user -> do
                    bloqueado <- Lockable.isLocked user
                    if
                        | bloqueado -> recusar "Conta bloqueada por excesso de tentativas. Tente mais tarde ou peça ao administrador para redefinir a senha."
                        | verifyPassword user (param @Text "password") -> do
                            login user
                            _ <- user |> set #failedLoginAttempts 0 |> updateRecord
                            destino <- getSessionAndClear "IHP.LoginSupport.redirectAfterLogin"
                            redirectToPathSeeOther (fromMaybe "/" destino)
                        | otherwise -> do
                            atualizado <- user |> incrementField #failedLoginAttempts |> updateRecord
                            when (atualizado.failedLoginAttempts >= Sessions.maxFailedLoginAttempts atualizado) do
                                _ <- Lockable.lock atualizado
                                pure ()
                            recusar "E-mail ou senha incorretos."
      where
        recusar mensagem = do
            setErrorMessage mensagem
            redirectTo NewSessionAction

instance Sessions.SessionsControllerConfig User
