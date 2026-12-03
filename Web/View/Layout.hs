module Web.View.Layout (defaultLayout, Html) where

import IHP.ViewPrelude
import IHP.Environment
import Generated.Types
import Web.Types
import Web.Routes
import Application.Helper.View

defaultLayout :: Html -> Html
defaultLayout inner = [hsx|
<!DOCTYPE html>
<html lang="pt-BR">
    <head>
        {metaTags}

        {stylesheets}
        {scripts}

        <title>{pageTitleOrDefault "Gestão de Alunos"}</title>
    </head>
    <body>
        <nav class="navbar navbar-expand bg-body-tertiary border-bottom">
            <div class="container">
                <a class="navbar-brand" href={WelcomeAction}>Gestão de Alunos</a>
                {renderMenu currentUserOrNothing}
            </div>
        </nav>
        <div class="container mt-4">
            {renderFlashMessages}
            {inner}
        </div>
        <footer class="container border-top mt-5 py-3 small">
            <a class="text-muted" href={PrivacyAction}>Privacidade e proteção de dados</a>
        </footer>
    </body>
</html>
|]

renderMenu :: Maybe User -> Html
renderMenu Nothing = mempty
renderMenu (Just user) = [hsx|
    <div class="navbar-nav me-auto">
        <a class="nav-link" href={WelcomeAction}>Painel</a>
        <a class="nav-link" href={StudentsAction}>Alunos</a>
        <a class="nav-link" href={CoursesAction}>Cursos</a>
        <a class="nav-link" href={EnrollmentsAction}>Matrículas</a>
        <a class="nav-link" href={GradesAction}>Notas</a>
        {when (podeAcessar user.role_ Usuarios Ler) linkUsuarios}
        {when (podeAcessar user.role_ Auditoria Ler) linkAuditoria}
    </div>
    <div class="navbar-nav align-items-center">
        <span class="navbar-text me-3">{user.name} · <span class="badge bg-secondary">{descreverPapel user.role_}</span></span>
        <a class="nav-link js-delete js-delete-no-confirm" href={DeleteSessionAction}>Sair</a>
    </div>
|]
  where
    linkUsuarios = [hsx|<a class="nav-link" href={UsersAction}>Usuários</a>|]
    linkAuditoria = [hsx|<a class="nav-link" href={AuditEventsAction}>Auditoria</a>|]

stylesheets :: Html
stylesheets = [hsx|
        <link rel="stylesheet" href={assetPath "/vendor/bootstrap-5.3.8/bootstrap.min.css"}/>
        <link rel="stylesheet" href={assetPath "/vendor/flatpickr.min.css"}/>
        <link rel="stylesheet" href={assetPath "/app.css"}/>
    |]

scripts :: Html
scripts = [hsx|
        {when isDevelopment devScripts}
        <script src={assetPath "/vendor/jquery-4.0.0.slim.min.js"}></script>
        <script src={assetPath "/vendor/timeago.js"}></script>
        <script src={assetPath "/vendor/popper-2.11.6.min.js"}></script>
        <script src={assetPath "/vendor/bootstrap-5.3.8/bootstrap.min.js"}></script>
        <script src={assetPath "/vendor/flatpickr.js"}></script>
        <script src={assetPath "/vendor/morphdom-umd.min.js"}></script>
        <script src={assetPath "/vendor/turbolinks.js"}></script>
        <script src={assetPath "/vendor/turbolinksInstantClick.js"}></script>
        <script src={assetPath "/vendor/turbolinksMorphdom.js"}></script>
        <script src={assetPath "/helpers.js"}></script>
        <script src={assetPath "/ihp-auto-refresh.js"}></script>
        <script src={assetPath "/app.js"}></script>
    |]

devScripts :: Html
devScripts = [hsx|
        <script id="livereload-script" src={assetPath "/livereload.js"} data-ws={liveReloadWebsocketUrl}></script>
    |]

metaTags :: Html
metaTags = [hsx|
    <meta charset="utf-8"/>
    <meta name="viewport" content="width=device-width, initial-scale=1, shrink-to-fit=no"/>
    <meta property="og:title" content="Gestão de Alunos"/>
    <meta property="og:type" content="website"/>
    <meta property="og:description" content="Sistema de gerenciamento de alunos, cursos, matrículas e notas"/>
    {autoRefreshMeta}
|]
