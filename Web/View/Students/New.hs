module Web.View.Students.New where
import Web.View.Prelude

data NewView = NewView { student :: Student }

instance View NewView where
    html NewView { .. } = [hsx|
        {breadcrumb}
        <h1>Novo aluno</h1>
        {renderForm student}
    |]
        where
            breadcrumb = renderBreadcrumb
                [ breadcrumbLink "Alunos" StudentsAction
                , breadcrumbText "Novo aluno"
                ]

renderForm :: Student -> Html
renderForm student = formFor student [hsx|
    {(textField #name) { fieldLabel = "Nome" }}
    {(textField #email) { fieldLabel = "E-mail", placeholder = "nome@email.com" }}
    {(textField #registrationNumber) { fieldLabel = "RA (registro acadêmico)", placeholder = "2026001", helpText = "7 dígitos" }}
    {(textField #cpf) { fieldLabel = "CPF", placeholder = "000.000.000-00", helpText = "Opcional. Fica cifrado no banco e só o administrador vê completo." }}
    {submitButton { label = "Cadastrar" }}
|]
