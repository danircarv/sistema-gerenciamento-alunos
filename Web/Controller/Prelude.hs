module Web.Controller.Prelude
( module Web.Types
, module Application.Helper.Controller
, module IHP.ControllerPrelude
, module Generated.Types
, exigirAcesso
, chaveDaAplicacao
, configuracaoDaAplicacao
)
where

import Web.Types
import Application.Helper.Controller
import IHP.ControllerPrelude
import Generated.Types
import Web.Routes

exigirAcesso :: (?context :: ControllerContext, ?request :: Request, ?respond :: Respond) => Recurso -> Acao -> IO ()
exigirAcesso recurso acao = do
    ensureIsUser
    let papel = currentUser.role_
    unless (podeAcessar papel recurso acao) do
        setErrorMessage (mensagemDeAcessoNegado papel recurso)
        earlyReturn (redirectToPath "/")

chaveDaAplicacao :: (?context :: ControllerContext) => ChaveDeCriptografia
chaveDaAplicacao = getAppConfig @ChaveDeCriptografia

configuracaoDaAplicacao :: (?context :: ControllerContext) => Configuracao
configuracaoDaAplicacao = getAppConfig @Configuracao
