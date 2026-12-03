module Web.View.AuditEvents.Index where
import Web.View.Prelude

data IndexView = IndexView
    { eventos :: [AuditEvent]
    , nomesDosUsuarios :: [(UUID, Text)]
    , nomesDosAlunos :: [(UUID, Text)]
    }

instance View IndexView where
    html IndexView { .. } = [hsx|
        {breadcrumb}
        <h1>Auditoria</h1>
        <p class="text-muted">Quem viu o CPF completo, cadastrou, editou, exportou, anonimizou ou excluiu um aluno, e quando. O registro guarda só ids, nunca o dado pessoal, e não é apagado junto com o aluno. Mostra os 200 eventos mais recentes.</p>
        <div class="table-responsive">
            <table class="table table-sm">
                <thead>
                    <tr><th>Quando</th><th>Usuário</th><th>Ação</th><th>Aluno</th></tr>
                </thead>
                <tbody>{forEach eventos renderEvento}</tbody>
            </table>
        </div>
        {when (null eventos) semEventos}
    |]
        where
            breadcrumb = renderBreadcrumb [breadcrumbText "Auditoria"]
            semEventos = [hsx|<p class="text-muted">Nenhum evento registrado ainda.</p>|]

            renderEvento :: AuditEvent -> Html
            renderEvento evento = [hsx|
                <tr>
                    <td class="text-nowrap">{formatarDataHora evento.createdAt}</td>
                    <td>{fromMaybe "usuário excluído" (lookup evento.userId nomesDosUsuarios)}</td>
                    <td>{descreverEvento evento.action}</td>
                    <td>{renderAluno evento.studentId}</td>
                </tr>
            |]

            renderAluno :: Maybe UUID -> Html
            renderAluno Nothing = mempty
            renderAluno (Just alunoId) = case lookup alunoId nomesDosAlunos of
                Just nome -> [hsx|<a href={ShowStudentAction (Id alunoId)}>{nome}</a>|]
                Nothing -> [hsx|<span class="text-muted">aluno excluído</span>|]
