module Web.View.Students.Edit where
import Web.View.Prelude

data EditView = EditView { student :: Student }

instance View EditView where
    html EditView { .. } = [hsx|
        {breadcrumb}
        <h1>Editar aluno</h1>
        {renderForm student}
    |]
        where
            breadcrumb = renderBreadcrumb
                [ breadcrumbLink "Alunos" StudentsAction
                , breadcrumbText "Editar aluno"
                ]

renderForm :: Student -> Html
renderForm student = formFor student [hsx|
    {(textField #name) { fieldLabel = "Nome" }}
    {(textField #email) { fieldLabel = "E-mail", placeholder = "nome@email.com" }}
    {(textField #registrationNumber) { fieldLabel = "RA (registro acadêmico)", placeholder = "2026001", helpText = "7 dígitos" }}
    {(textField #cpf) { fieldLabel = "CPF", placeholder = "000.000.000-00", helpText = "Opcional. Fica cifrado no banco e só o administrador vê completo." }}
    {submitButton { label = "Salvar" }}
|]
