module Web.View.Users.New where
import Web.View.Prelude

data NewView = NewView { user :: User }

instance View NewView where
    html NewView { .. } = [hsx|
        {breadcrumb}
        <h1>Novo usuário</h1>
        {renderForm user}
    |]
        where
            breadcrumb = renderBreadcrumb
                [ breadcrumbLink "Usuários" UsersAction
                , breadcrumbText "Novo usuário"
                ]

renderForm :: User -> Html
renderForm user = formFor user [hsx|
    {(textField #name) { fieldLabel = "Nome" }}
    {(textField #email) { fieldLabel = "E-mail" }}
    {seletorDePapel user}
    {(passwordField #passwordHash) { fieldLabel = "Senha", helpText = "Mínimo de 8 caracteres, com letras e números." }}
    {submitButton { label = "Cadastrar" }}
|]
