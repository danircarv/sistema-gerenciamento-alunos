module Web.View.Enrollments.New where
import Web.View.Prelude
import Web.View.Enrollments.Form

data NewView = NewView { enrollment :: Enrollment, opcoes :: OpcoesDoFormulario }

instance View NewView where
    html NewView { .. } = [hsx|
        {breadcrumb}
        <h1>Nova matrícula</h1>
        {renderForm enrollment opcoes}
    |]
        where
            breadcrumb = renderBreadcrumb
                [ breadcrumbLink "Matrículas" EnrollmentsAction
                , breadcrumbText "Nova matrícula"
                ]

renderForm :: Enrollment -> OpcoesDoFormulario -> Html
renderForm enrollment OpcoesDoFormulario { .. } = formFor enrollment [hsx|
    {(selectField #studentId students) { fieldLabel = "Aluno", placeholder = "Selecione" }}
    {(selectField #courseId courses) { fieldLabel = "Curso", placeholder = "Selecione" }}
    {(textField #semester) { fieldLabel = "Semestre", placeholder = "2026.2", helpText = ajudaDoSemestre sugestoesDeSemestre, additionalAttributes = [("list", "semestres-sugeridos")] }}
    {renderSugestoes sugestoesDeSemestre}
    {submitButton { label = "Matricular" }}
|]
