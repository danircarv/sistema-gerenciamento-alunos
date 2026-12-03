module Web.Controller.Users where

import Web.Controller.Prelude
import Web.View.Users.Index
import Web.View.Users.New
import Web.View.Users.Edit
import IHP.AuthSupport.Lockable (isLocked)

instance Controller UsersController where
    beforeAction = exigirAcesso Usuarios case ?theAction of
        UsersAction -> Ler
        _ -> Escrever

    action UsersAction = do
        users <- query @User |> orderBy #name |> fetch
        linhas <- forM users \user -> do
            bloqueado <- isLocked user
            pure (user, bloqueado)
        render IndexView { .. }

    action NewUserAction = do
        let user = newRecord @User |> set #role_ Professor
        render NewView { .. }

    action CreateUserAction = do
        newRecord @User
            |> buildUser
            |> fill @'["passwordHash"]
            |> validateField #passwordHash (validarCom validarSenha)
            |> validarUnico #email "Este e-mail já está cadastrado"
            >>= ifValid \case
                Left user -> render NewView { user = user |> set #passwordHash "" }
                Right user -> do
                    hash <- hashPassword user.passwordHash
                    comResultado (salvar createRecord (user |> set #passwordHash hash))
                        (\erro -> do
                            avisarErro erro
                            render NewView { user = user |> set #passwordHash "" })
                        (\_ -> do
                            setSuccessMessage "Usuário criado"
                            redirectTo UsersAction)

    action EditUserAction { userId } = do
        user <- fetch userId
        render EditView { user = user |> set #passwordHash "" }

    action UpdateUserAction { userId } = do
        user <- fetch userId
        let novaSenha = paramOrDefault @Text "" "passwordHash"
        user
            |> buildUser
            |> comNovaSenha novaSenha
            |> manterProprioAcesso
            |> validarUnico #email "Este e-mail já está cadastrado"
            >>= ifValid \case
                Left user -> render EditView { user = user |> set #passwordHash "" }
                Right user -> do
                    comSenha <- trocarSenha novaSenha user
                    comResultado (salvar updateRecord comSenha)
                        (\erro -> do
                            avisarErro erro
                            render EditView { user = user |> set #passwordHash "" })
                        (\_ -> do
                            setSuccessMessage "Usuário atualizado"
                            redirectTo UsersAction)

    action DeleteUserAction { userId } = do
        comResultado (excluirUsuario currentUserId userId)
            avisarErro
            (\() -> setSuccessMessage "Usuário excluído")
        redirectTo UsersAction

buildUser :: (?request :: Request) => User -> User
buildUser user = user
    |> fill @'["name", "email", "role_"]
    |> traduzirFalhas
    |> validateField #name (validarCom (validarNaoVazio "nome"))
    |> validateField #email (validarCom validarEmail)

comNovaSenha :: Text -> User -> User
comNovaSenha "" user = user
comNovaSenha senha user = user
    |> set #passwordHash senha
    |> validateField #passwordHash (validarCom validarSenha)

manterProprioAcesso :: (?context :: ControllerContext, ?request :: Request) => User -> User
manterProprioAcesso user
    | user.id == currentUserId && user.role_ /= Admin =
        user |> attachFailure #role_ "Você não pode remover o próprio acesso de administrador"
    | otherwise = user

-- | Senha nova vira hash PBKDF2 com sal e desbloqueia a conta.
trocarSenha :: Text -> User -> IO User
trocarSenha "" user = pure user
trocarSenha senha user = do
    hash <- hashPassword senha
    pure (user |> set #passwordHash hash |> set #failedLoginAttempts 0 |> set #lockedAt Nothing)
