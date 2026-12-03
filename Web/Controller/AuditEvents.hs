module Web.Controller.AuditEvents where

import Web.Controller.Prelude
import Web.View.AuditEvents.Index

instance Controller AuditEventsController where
    beforeAction = exigirAcesso Auditoria Ler

    -- | Os 200 eventos mais recentes. Os nomes vêm das tabelas atuais: um aluno
    -- anonimizado aparece como anonimizado, e um excluído aparece como excluído.
    action AuditEventsAction = do
        eventos <- query @AuditEvent |> orderByDesc #createdAt |> limit 200 |> fetch
        usuarios <- query @User |> filterWhereIn (#id, map (Id . (.userId)) eventos) |> fetch
        alunos <- query @Student |> filterWhereIn (#id, mapMaybe (fmap Id . (.studentId)) eventos) |> fetch
        let nomesDosUsuarios = [(unpackId usuario.id, usuario.name) | usuario <- usuarios]
            nomesDosAlunos = [(unpackId aluno.id, aluno.name) | aluno <- alunos]
        render IndexView { .. }
