module Web.View.Users.Edit where
import Web.View.Prelude

data EditView = EditView { user :: User }

instance View EditView where
    html EditView { .. } = [hsx|
        {breadcrumb}
        <h1>Editar usuário</h1>
        {renderForm user}
    |]
        where
            breadcrumb = renderBreadcrumb
                [ breadcrumbLink "Usuários" UsersAction
                , breadcrumbText "Editar usuário"
                ]

renderForm :: User -> Html
renderForm user = formFor user [hsx|
    {(textField #name) { fieldLabel = "Nome" }}
    {(textField #email) { fieldLabel = "E-mail" }}
    {seletorDePapel user}
    {(passwordField #passwordHash) { fieldLabel = "Senha", helpText = "Deixe em branco para manter a senha atual. Uma senha nova também desbloqueia a conta." }}
    {submitButton { label = "Salvar" }}
|]
