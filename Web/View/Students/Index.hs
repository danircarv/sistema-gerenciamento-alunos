module Web.View.Students.Index where
import Web.View.Prelude

data IndexView = IndexView { students :: [Student], pagina :: Pagina }

instance View IndexView where
    html IndexView { .. } = [hsx|
        {breadcrumb}

        <h1>Alunos <a href={pathTo NewStudentAction} class="btn btn-primary ms-4">+ Novo</a></h1>
        <div class="table-responsive">
            <table class="table">
                <thead>
                    <tr>
                        <th>Nome</th>
                        <th>E-mail</th>
                        <th>RA</th>
                        <th></th>
                        <th></th>
                        <th></th>
                    </tr>
                </thead>
                <tbody>{forEach students renderStudent}</tbody>
            </table>
        </div>
        {renderPaginacao pagina (pathTo StudentsAction)}
    |]
        where
            breadcrumb = renderBreadcrumb
                [ breadcrumbLink "Alunos" StudentsAction
                ]

renderStudent :: Student -> Html
renderStudent student = [hsx|
    <tr>
        <td>{student.name}</td>
        <td>{student.email}</td>
        <td>{student.registrationNumber}</td>
        <td><a href={ShowStudentAction student.id}>Ver</a></td>
        <td><a href={EditStudentAction student.id} class="text-muted">Editar</a></td>
        <td><a href={DeleteStudentAction student.id} class="js-delete text-muted" data-confirm="Excluir este aluno? Todas as matrículas e notas dele também serão apagadas.">Excluir</a></td>
    </tr>
|]
