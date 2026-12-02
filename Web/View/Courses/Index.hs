module Web.View.Courses.Index where
import Web.View.Prelude

data IndexView = IndexView { linhas :: [(Course, ResumoCurso)] }

instance View IndexView where
    html IndexView { .. } = [hsx|
        {breadcrumb}

        <h1>Cursos <a href={pathTo NewCourseAction} class="btn btn-primary ms-4">+ Novo</a></h1>
        <div class="table-responsive">
            <table class="table">
                <thead>
                    <tr>
                        <th>Nome</th>
                        <th>Código</th>
                        <th>Matrículas ativas</th>
                        <th>Média da turma</th>
                        <th></th>
                        <th></th>
                        <th></th>
                    </tr>
                </thead>
                <tbody>{forEach linhas renderCourse}</tbody>
            </table>
        </div>
    |]
        where
            breadcrumb = renderBreadcrumb
                [ breadcrumbLink "Cursos" CoursesAction
                ]

renderCourse :: (Course, ResumoCurso) -> Html
renderCourse (course, resumo) = [hsx|
    <tr>
        <td>{course.name}</td>
        <td>{course.code}</td>
        <td>{tshow resumo.matriculados}</td>
        <td>{formatarMedia resumo.mediaDaTurma}</td>
        <td><a href={ShowCourseAction course.id}>Ver</a></td>
        <td><a href={EditCourseAction course.id} class="text-muted">Editar</a></td>
        <td><a href={DeleteCourseAction course.id} class="js-delete text-muted" data-confirm="Excluir este curso? Todas as matrículas e notas dele também serão apagadas.">Excluir</a></td>
    </tr>
|]
