module Web.View.Courses.Show where
import Web.View.Prelude

data ShowView = ShowView { course :: Course, matriculas :: [Matricula], resumo :: ResumoCurso }

instance View ShowView where
    html ShowView { .. } = [hsx|
        {breadcrumb}
        <h1>{course.code} · {course.name}</h1>

        <div class="row g-3 mb-4">
            {indicador "Matrículas ativas" (tshow resumo.matriculados)}
            {indicador "Média da turma" (formatarMedia resumo.mediaDaTurma)}
            {indicador "Aprovados" (tshow resumo.aprovadosNaTurma)}
            {indicador "Maior média" (formatarMedia medias.maior)}
            {indicador "Menor média" (formatarMedia medias.menor)}
            {indicador "Notas lançadas" (tshow (length (todasAsAvaliacoes (matriculasAtivas matriculas))))}
        </div>

        <h2 class="h5">Alunos da turma</h2>
        <p class="small text-muted">Os indicadores contam só as matrículas ativas; as encerradas aparecem na lista como histórico.</p>
        <table class="table">
            <thead>
                <tr><th>Aluno</th><th>Semestre</th><th>Estado</th><th>Notas</th><th>Média</th><th>Situação em curso</th></tr>
            </thead>
            <tbody>{forEach matriculas renderLinha}</tbody>
        </table>
    |]
        where
            medias = estatisticas (mediasComNota (matriculasAtivas matriculas))
            breadcrumb = renderBreadcrumb
                            [ breadcrumbLink "Cursos" CoursesAction
                            , breadcrumbText "Curso"
                            ]

renderLinha :: Matricula -> Html
renderLinha matricula@Matricula { aluno = Aluno { nomeAluno }, semestre, estado, avaliacoes } = [hsx|
    <tr>
        <td>{nomeAluno}</td>
        <td>{semestre}</td>
        <td>{renderEstado estado}</td>
        <td>{notasEmTexto avaliacoes}</td>
        <td>{formatarMedia (mediaDaMatricula matricula)}</td>
        <td>{renderSituacao (situacaoDaMatricula matricula)}</td>
    </tr>
|]
