module Web.View.Users.Index where
import Web.View.Prelude

data IndexView = IndexView { linhas :: [(User, Bool)] }

instance View IndexView where
    html IndexView { .. } = [hsx|
        <h1>Usuários <a href={pathTo NewUserAction} class="btn btn-primary ms-4">+ Novo</a></h1>
        <p class="text-muted">Senhas guardadas só como hash PBKDF2-SHA256 com sal. A conta é bloqueada após várias tentativas de login erradas.</p>
        <div class="table-responsive">
            <table class="table">
                <thead>
                    <tr><th>Nome</th><th>E-mail</th><th>Perfil</th><th>Situação</th><th></th><th></th></tr>
                </thead>
                <tbody>{forEach linhas renderUser}</tbody>
            </table>
        </div>
    |]

renderUser :: (User, Bool) -> Html
renderUser (user, bloqueado) = [hsx|
    <tr>
        <td>{user.name}</td>
        <td>{user.email}</td>
        <td><span class="badge bg-secondary">{descreverPapel user.role_}</span></td>
        <td>{situacao}</td>
        <td><a href={EditUserAction user.id} class="text-muted">Editar</a></td>
        <td><a href={DeleteUserAction user.id} class="js-delete text-muted" data-confirm="Excluir este usuário?">Excluir</a></td>
    </tr>
|]
  where
    situacao
        | bloqueado = [hsx|<span class="badge bg-danger">Bloqueado</span>|]
        | user.failedLoginAttempts > 0 = [hsx|<span class="text-muted small">{tshow user.failedLoginAttempts} tentativa(s) erradas</span>|]
        | otherwise = [hsx|<span class="badge bg-success">Ativo</span>|]
