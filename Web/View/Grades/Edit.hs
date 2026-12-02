module Web.View.Grades.Edit where
import Web.View.Prelude

data EditView = EditView { grade :: Grade, opcoes :: [OpcaoMatricula] }

instance View EditView where
    html EditView { .. } = [hsx|
        {breadcrumb}
        <h1>Editar nota</h1>
        {renderForm grade opcoes}
    |]
        where
            breadcrumb = renderBreadcrumb
                [ breadcrumbLink "Notas" GradesAction
                , breadcrumbText "Editar nota"
                ]

renderForm :: Grade -> [OpcaoMatricula] -> Html
renderForm grade opcoes = formFor grade [hsx|
    {(selectField #enrollmentId opcoes) { fieldLabel = "Matrícula (só as ativas)", placeholder = "Selecione" }}
    {(textField #description) { fieldLabel = "Descrição", placeholder = "Prova 1" }}
    {(numberField #value) { fieldLabel = "Nota", additionalAttributes = [("step", "0.01")], helpText = "De 0 a 10" }}
    {(numberField #weight) { fieldLabel = "Peso", additionalAttributes = [("step", "0.01")], helpText = "Peso na média ponderada (padrão 1)" }}
    {submitButton { label = "Salvar" }}
|]
