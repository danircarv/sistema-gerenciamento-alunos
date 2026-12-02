module Web.View.Enrollments.Show where
import Web.View.Prelude

data MatriculaLigada = MatriculaLigada { idLigada :: Id Enrollment, rotulo :: Text }

data ShowView = ShowView
    { enrollment :: Enrollment
    , student :: Student
    , course :: Course
    , grades :: [Grade]
    , matricula :: Matricula
    , substituta :: Maybe MatriculaLigada
    , anterior :: Maybe MatriculaLigada
    }

instance View ShowView where
    html ShowView { .. } = [hsx|
        {breadcrumb}
        <h1>{student.name} — {course.name}</h1>
        <p class="text-muted">
            Semestre {enrollment.semester} · RA {student.registrationNumber} · {renderEstado enrollment.status}
            {acoesDaMatricula}
        </p>
        {renderLigacoes enrollment substituta anterior}

        <div class="row g-3 mb-4">
            <div class="col-md-4">
                <div class="card h-100"><div class="card-body">
                    <div class="text-muted small">Média ponderada</div>
                    <div class="display-6">{formatarMedia (mediaDaMatricula matricula)}</div>
                    <div class="text-muted small">{resumirAvaliacoes matricula.avaliacoes}</div>
                </div></div>
            </div>
            <div class="col-md-4">
                <div class="card h-100"><div class="card-body">
                    <div class="text-muted small">Situação em curso</div>
                    <div class="fs-4 mt-2">{renderSituacao (situacaoDaMatricula matricula)}</div>
                    <div class="text-muted small mt-2">Aprovado ≥ 7 · Recuperação ≥ 5 · Reprovado &lt; 5</div>
                </div></div>
            </div>
            <div class="col-md-4">
                <div class="card h-100"><div class="card-body">
                    <div class="text-muted small">Cálculo</div>
                    {renderCalculo matricula.avaliacoes}
                </div></div>
            </div>
        </div>

        <h2 class="h4">Notas {botaoNovaNota}</h2>
        <div class="table-responsive">
            <table class="table">
                <thead>
                    <tr>
                        <th>Descrição</th>
                        <th>Nota</th>
                        <th>Peso</th>
                        <th>Nota × peso</th>
                        <th></th>
                        <th></th>
                    </tr>
                </thead>
                <tbody>{forEach grades (renderGrade editavel)}</tbody>
            </table>
        </div>
    |]
        where
            ativa = enrollment.status == Ativa
            papel = currentUser.role_
            editavel = ativa && podeAcessar papel Notas Escrever
            breadcrumb = renderBreadcrumb
                            [ breadcrumbLink "Matrículas" EnrollmentsAction
                            , breadcrumbText "Matrícula"
                            ]
            acoesDaMatricula
                | ativa && podeAcessar papel Matriculas Escrever =
                    [hsx|<a href={NewTransferAction enrollment.id} class="btn btn-outline-primary btn-sm ms-3">Trocar matrícula</a>|]
                | otherwise = mempty
            botaoNovaNota
                | editavel =
                    [hsx|<a href={pathTo NewGradeAction <> "?enrollmentId=" <> inputValue enrollment.id} class="btn btn-primary btn-sm ms-3">+ Nova nota</a>|]
                | otherwise = mempty

renderLigacoes :: Enrollment -> Maybe MatriculaLigada -> Maybe MatriculaLigada -> Html
renderLigacoes enrollment substituta anterior = [hsx|{encerramento}{deOnde}|]
  where
    encerramento = case (enrollment.closedAt, substituta) of
        (Just quando, Just MatriculaLigada { idLigada, rotulo }) -> [hsx|
            <div class="alert alert-secondary">
                Encerrada em {formatarData quando}. Substituída pela matrícula <a href={ShowEnrollmentAction idLigada}>{rotulo}</a>.
                As notas abaixo ficam como histórico.
            </div>|]
        (Just quando, Nothing) -> [hsx|<div class="alert alert-secondary">Encerrada em {formatarData quando}. As notas abaixo ficam como histórico.</div>|]
        _ -> mempty
    deOnde = case anterior of
        Just MatriculaLigada { idLigada, rotulo } ->
            [hsx|<p class="small text-muted">Criada a partir da troca da matrícula <a href={ShowEnrollmentAction idLigada}>{rotulo}</a>.</p>|]
        Nothing -> mempty

renderCalculo :: [Avaliacao] -> Html
renderCalculo avaliacoes = case termosDaMedia avaliacoes of
    Nothing -> [hsx|<p class="mt-2 mb-0">Lance a primeira nota para calcular a média.</p>|]
    Just (somaPonderada, somaDosPesos, media) -> [hsx|
        <p class="mt-2 mb-1"><code>Σ(nota × peso) ÷ Σ(peso)</code></p>
        <p class="mb-0"><code>{formatarNota somaPonderada} ÷ {formatarNota somaDosPesos} = {formatarNota media}</code></p>
    |]

renderGrade :: Bool -> Grade -> Html
renderGrade editavel grade = [hsx|
    <tr>
        <td>{grade.description}</td>
        <td>{formatarNota grade.value}</td>
        <td>{formatarNota grade.weight}</td>
        <td>{formatarNota (grade.value * grade.weight)}</td>
        {acoes}
    </tr>
|]
  where
    acoes
        | editavel = [hsx|
            <td><a href={EditGradeAction grade.id} class="text-muted">Editar</a></td>
            <td><a href={DeleteGradeAction grade.id} class="js-delete text-muted" data-confirm="Excluir esta nota?">Excluir</a></td>|]
        | otherwise = [hsx|<td></td><td></td>|]
