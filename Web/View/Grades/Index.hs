module Web.View.Grades.Index where
import Web.View.Prelude

data IndexView = IndexView { grades :: [Grade], opcoes :: [OpcaoMatricula], pagina :: Pagina }

instance View IndexView where
    html IndexView { .. } = [hsx|
        {breadcrumb}

        <h1>Notas <a href={pathTo NewGradeAction} class="btn btn-primary ms-4">+ Nova</a></h1>
        <div class="table-responsive">
            <table class="table">
                <thead>
                    <tr>
                        <th>Matrícula</th>
                        <th>Descrição</th>
                        <th>Nota</th>
                        <th>Peso</th>
                        <th></th>
                    </tr>
                </thead>
                <tbody>{forEach grades (renderGrade opcoes)}</tbody>
            </table>
        </div>
        {renderPaginacao pagina (pathTo GradesAction)}
    |]
        where
            breadcrumb = renderBreadcrumb
                [ breadcrumbLink "Notas" GradesAction
                ]

renderGrade :: [OpcaoMatricula] -> Grade -> Html
renderGrade opcoes grade = [hsx|
    <tr>
        <td><a href={ShowEnrollmentAction grade.enrollmentId}>{rotuloDaMatricula opcoes grade}</a></td>
        <td>{grade.description}</td>
        <td>{formatarNota grade.value}</td>
        <td>{formatarNota grade.weight}</td>
        <td><a href={ShowGradeAction grade.id}>Ver</a></td>
    </tr>
|]

rotuloDaMatricula :: [OpcaoMatricula] -> Grade -> Text
rotuloDaMatricula opcoes grade =
    maybe "—" (.rotuloDaOpcao) (find (\opcao -> opcao.matriculaDaOpcao.id == grade.enrollmentId) opcoes)
