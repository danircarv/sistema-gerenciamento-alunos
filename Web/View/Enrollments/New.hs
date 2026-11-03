module Web.View.Enrollments.New where
import Web.View.Prelude

data NewView = NewView
    { enrollment :: Enrollment
    , students :: [Student]
    , courses :: [Course]
    , sugestoesDeSemestre :: [Text]
    }

instance View NewView where
    html NewView { .. } = [hsx|
        {breadcrumb}
        <h1>New Enrollment</h1>
        {renderForm enrollment students courses sugestoesDeSemestre}
    |]
        where
            breadcrumb = renderBreadcrumb
                [ breadcrumbLink "Enrollments" EnrollmentsAction
                , breadcrumbText "New Enrollment"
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
