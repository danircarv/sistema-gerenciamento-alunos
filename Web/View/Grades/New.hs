module Web.View.Grades.New where
import Web.View.Prelude

data NewView = NewView { grade :: Grade, opcoes :: [OpcaoMatricula] }

instance View NewView where
    html NewView { .. } = [hsx|
        {breadcrumb}
        <h1>Nova nota</h1>
        {renderForm grade opcoes}
    |]
        where
            breadcrumb = renderBreadcrumb
                [ breadcrumbLink "Notas" GradesAction
                , breadcrumbText "Nova nota"
                ]

renderForm :: Grade -> [OpcaoMatricula] -> Html
renderForm grade opcoes = formFor grade [hsx|
    {(selectField #enrollmentId opcoes) { fieldLabel = "Matrícula (só as ativas)", placeholder = "Selecione" }}
    {(textField #description) { fieldLabel = "Descrição", placeholder = "Prova 1" }}
    {(numberField #value) { fieldLabel = "Nota", additionalAttributes = [("step", "0.01")], helpText = "De 0 a 10" }}
    {(numberField #weight) { fieldLabel = "Peso", additionalAttributes = [("step", "0.01")], helpText = "Peso na média ponderada (padrão 1)" }}
    {submitButton { label = "Lançar nota" }}
|]
