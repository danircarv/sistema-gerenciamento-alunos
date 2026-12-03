module Web.View.Enrollments.Index where
import Web.View.Prelude

data IndexView = IndexView { linhas :: [LinhaMatricula], pagina :: Pagina }

data LinhaMatricula = LinhaMatricula
    { enrollment :: Enrollment
    , student :: Student
    , course :: Course
    , media :: Maybe Double
    }

instance View IndexView where
    html IndexView { .. } = [hsx|
        {breadcrumb}

        <h1>Matrículas <a href={pathTo NewEnrollmentAction} class="btn btn-primary ms-4">+ Nova</a></h1>
        <p class="text-muted">Matrícula não é alterada: para mudar curso ou semestre, use "Trocar". A anterior fica encerrada no histórico.</p>
        <div class="table-responsive">
            <table class="table">
                <thead>
                    <tr>
                        <th>Aluno</th>
                        <th>Curso</th>
                        <th>Semestre</th>
                        <th>Estado</th>
                        <th>Média</th>
                        <th>Situação em curso</th>
                        <th></th>
                        <th></th>
                        <th></th>
                    </tr>
                </thead>
                <tbody>{forEach linhas renderEnrollment}</tbody>
            </table>
        </div>
        {renderPaginacao pagina (pathTo EnrollmentsAction)}
    |]
        where
            breadcrumb = renderBreadcrumb
                [ breadcrumbLink "Matrículas" EnrollmentsAction
                ]

renderEnrollment :: LinhaMatricula -> Html
renderEnrollment LinhaMatricula { .. } = [hsx|
    <tr class={classeDaLinha}>
        <td>{student.name}</td>
        <td>{course.code} · {course.name}</td>
        <td>{enrollment.semester}</td>
        <td>{renderEstado enrollment.status}</td>
        <td>{formatarMedia media}</td>
        <td>{renderSituacao (classificar media)}</td>
        <td><a href={ShowEnrollmentAction enrollment.id}>Ver</a></td>
        <td>{trocar}</td>
        <td><a href={DeleteEnrollmentAction enrollment.id} class="js-delete text-muted" data-confirm="Excluir esta matrícula? As notas dela também serão apagadas.">Excluir</a></td>
    </tr>
|]
  where
    ativa = enrollment.status == Ativa
    classeDaLinha :: Text
    classeDaLinha = if ativa then "" else "text-muted"
    trocar
        | ativa = [hsx|<a href={NewTransferAction enrollment.id} class="text-muted">Trocar</a>|]
        | otherwise = mempty
