module Web.View.Grades.Show where
import Web.View.Prelude
import Web.View.Grades.Index (rotuloDaMatricula)

data ShowView = ShowView { grade :: Grade, opcoes :: [OpcaoMatricula] }

instance View ShowView where
    html ShowView { .. } = [hsx|
        {breadcrumb}
        <h1>Nota</h1>
        <dl>
            <dt>Matrícula</dt><dd><a href={ShowEnrollmentAction grade.enrollmentId}>{rotuloDaMatricula opcoes grade}</a></dd>
            <dt>Descrição</dt><dd>{grade.description}</dd>
            <dt>Nota</dt><dd>{formatarNota grade.value}</dd>
            <dt>Peso</dt><dd>{formatarNota grade.weight}</dd>
        </dl>
    |]
        where
            breadcrumb = renderBreadcrumb
                            [ breadcrumbLink "Notas" GradesAction
                            , breadcrumbText "Nota"
                            ]
