module Web.Controller.Prelude
( module Web.Types
, module Application.Helper.Controller
, module IHP.ControllerPrelude
, module Generated.Types
, exigirAcesso
, chaveDaAplicacao
, configuracaoDaAplicacao
, avisarErro
, registrarSeInterno
)
where

import Web.Types
import Application.Helper.Controller
import IHP.ControllerPrelude
import Generated.Types
import Web.Routes
import qualified System.IO as IO

exigirAcesso :: (?context :: ControllerContext, ?request :: Request) => Recurso -> Acao -> IO ()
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

-- | Mostra a mensagem do erro no topo da próxima página e registra as falhas internas.
avisarErro :: (?context :: ControllerContext) => ErroAplicacao -> IO ()
avisarErro erro = do
    registrarSeInterno erro
    setErrorMessage (mensagemDoErro erro)

-- | Erros do usuário (validação, regra de negócio) são uso normal e não vão para o log.
-- Falhas internas (banco fora do ar, cifra) vão para o stderr com o detalhe técnico,
-- que nunca aparece para o usuário.
registrarSeInterno :: ErroAplicacao -> IO ()
registrarSeInterno erro =
    when (gravidadeDoErro erro == FalhaInterna) do
        IO.hPutStrLn IO.stderr (cs ("[falha interna] " <> tshow erro))
