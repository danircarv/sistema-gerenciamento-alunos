module Web.View.Enrollments.Edit where
import Web.View.Prelude

data EditView = EditView
    { enrollment :: Enrollment
    , students :: [Student]
    , courses :: [Course]
    , sugestoesDeSemestre :: [Text]
    }

instance View EditView where
    html EditView { .. } = [hsx|
        {breadcrumb}
        <h1>Edit Enrollment</h1>
        {renderForm enrollment students courses sugestoesDeSemestre}
    |]
        where
            breadcrumb = renderBreadcrumb
                [ breadcrumbLink "Enrollments" EnrollmentsAction
                , breadcrumbText "Edit Enrollment"
                ]

renderForm :: Enrollment -> [Student] -> [Course] -> [Text] -> Html
renderForm enrollment students courses sugestoesDeSemestre = formFor enrollment [hsx|
    {(selectField #studentId students) { fieldLabel = "Student" }}
    {(selectField #courseId courses) { fieldLabel = "Course" }}
    {(textField #semester) { placeholder = "2026.2", helpText = "Próximos semestres: " <> intercalate ", " sugestoesDeSemestre, additionalAttributes = [("list", "semestres-sugeridos")] }}
    <datalist id="semestres-sugeridos">{forEach sugestoesDeSemestre renderSugestao}</datalist>
    {submitButton}

|]

renderSugestao :: Text -> Html
renderSugestao semestre = [hsx|<option value={semestre}></option>|]
