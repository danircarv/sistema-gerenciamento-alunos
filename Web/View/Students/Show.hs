module Web.View.Students.Show where
import Web.View.Prelude

data ShowView = ShowView
    { student :: Student
    , matriculas :: [Matricula]
    , cpfExibido :: Text
    , cpfNoBanco :: Maybe Text
    , podeGerenciar :: Bool
    }

instance View ShowView where
    html ShowView { .. } = [hsx|
        {breadcrumb}
        <h1>{student.name}</h1>
        <p class="text-muted">{student.email} · RA {student.registrationNumber} · CPF {cpfExibido}</p>
        {renderCpfNoBanco cpfNoBanco}
        {renderDadosPessoais podeGerenciar student}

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

-- | Os pedidos do titular previstos na LGPD (art. 18): a cópia dos dados e a
-- anonimização. Só o administrador vê os botões; a rota também é barrada.
renderDadosPessoais :: Bool -> Student -> Html
renderDadosPessoais podeGerenciar student = case student.anonymizedAt of
    Just quando -> [hsx|
        <p class="alert alert-secondary">Dados pessoais anonimizados em {formatarData quando}, a pedido do titular. Matrículas e notas continuam no histórico, sem ligação com a pessoa.</p>
    |]
    Nothing | podeGerenciar -> [hsx|
        <div class="d-flex flex-wrap align-items-center gap-3 mb-4">
            <a class="btn btn-outline-secondary btn-sm" href={ExportStudentAction student.id} download="">Exportar dados do aluno (JSON)</a>
            <a class="btn btn-outline-danger btn-sm js-delete" href={AnonymizeStudentAction student.id} data-confirm={avisoDeAnonimizacao}>Anonimizar dados pessoais</a>
            <a class="small text-muted" href={PrivacyAction}>Como tratamos os dados</a>
        </div>
    |]
    Nothing -> mempty
  where
    avisoDeAnonimizacao :: Text
    avisoDeAnonimizacao = "Anonimizar este aluno? Nome, e-mail, RA e CPF serão substituídos e não poderão ser recuperados. Matrículas e notas continuam no histórico."
