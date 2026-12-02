module Web.View.Students.Show where
import Web.View.Prelude

data ShowView = ShowView
    { student :: Student
    , matriculas :: [Matricula]
    , cpfExibido :: Text
    , cpfNoBanco :: Maybe Text
    }

instance View ShowView where
    html ShowView { .. } = [hsx|
        {breadcrumb}
        <h1>{student.name}</h1>
        <p class="text-muted">{student.email} · RA {student.registrationNumber} · CPF {cpfExibido}</p>
        {renderCpfNoBanco cpfNoBanco}

        <div class="row g-3 mb-4">
            {indicador "Média geral" (formatarMedia (mediaGeral ativas))}
            {indicador "Matrículas ativas" (tshow (length ativas))}
            {indicador "Aprovação" (formatarPercentual (taxaDeAprovacao ativas))}
        </div>

        <h2 class="h5">Boletim</h2>
        <p class="small text-muted">Os indicadores contam só as matrículas ativas; as encerradas aparecem como histórico.</p>
        <table class="table">
            <thead>
                <tr><th>Curso</th><th>Semestre</th><th>Estado</th><th>Notas</th><th>Média</th><th>Situação em curso</th></tr>
            </thead>
            <tbody>{forEach matriculas renderLinha}</tbody>
        </table>
    |]
        where
            ativas = matriculasAtivas matriculas
            breadcrumb = renderBreadcrumb
                            [ breadcrumbLink "Alunos" StudentsAction
                            , breadcrumbText "Aluno"
                            ]

renderLinha :: Matricula -> Html
renderLinha matricula@Matricula { curso = Curso { codigoCurso, nomeCurso }, semestre, estado, avaliacoes } = [hsx|
    <tr>
        <td>{codigoCurso} · {nomeCurso}</td>
        <td>{semestre}</td>
        <td>{renderEstado estado}</td>
        <td>{notasEmTexto avaliacoes}</td>
        <td>{formatarMedia (mediaDaMatricula matricula)}</td>
        <td>{renderSituacao (situacaoDaMatricula matricula)}</td>
    </tr>
|]

renderCpfNoBanco :: Maybe Text -> Html
renderCpfNoBanco Nothing = mempty
renderCpfNoBanco (Just cifrado) = [hsx|
    <details class="mb-4">
        <summary class="text-muted small">Como o CPF está gravado no banco (AES-256-GCM)</summary>
        <code class="small text-break">{cifrado}</code>
    </details>
|]
