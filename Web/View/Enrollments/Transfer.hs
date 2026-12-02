module Web.View.Enrollments.Transfer where
import Web.View.Prelude
import Web.View.Enrollments.Form

data TransferView = TransferView
    { antiga :: Enrollment
    , student :: Student
    , course :: Course
    , enrollment :: Enrollment
    , opcoes :: OpcoesDoFormulario
    }

instance View TransferView where
    html TransferView { .. } = [hsx|
        {breadcrumb}
        <h1>Trocar matrícula</h1>
        <div class="alert alert-secondary">
            A matrícula atual de <strong>{student.name}</strong> em <strong>{course.code} · {course.name}</strong>
            ({antiga.semester}) será <strong>encerrada</strong> e continuará no histórico com as notas.
            Uma matrícula nova será criada com o curso e o semestre abaixo.
        </div>
        {renderForm antiga enrollment opcoes}
    |]
        where
            breadcrumb = renderBreadcrumb
                [ breadcrumbLink "Matrículas" EnrollmentsAction
                , breadcrumbLink "Matrícula atual" (ShowEnrollmentAction antiga.id)
                , breadcrumbText "Trocar"
                ]

renderForm :: Enrollment -> Enrollment -> OpcoesDoFormulario -> Html
renderForm antiga enrollment OpcoesDoFormulario { .. } = formForWithOptions enrollment (set #formAction (pathTo (CreateTransferAction antiga.id))) [hsx|
    {(selectField #courseId courses) { fieldLabel = "Novo curso", placeholder = "Selecione" }}
    {(textField #semester) { fieldLabel = "Semestre", placeholder = "2026.2", helpText = ajudaDoSemestre sugestoesDeSemestre, additionalAttributes = [("list", "semestres-sugeridos")] }}
    {renderSugestoes sugestoesDeSemestre}
    {submitButton { label = "Encerrar a atual e criar a nova" }}
|]
