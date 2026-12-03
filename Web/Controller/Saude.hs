module Web.Controller.Saude where

import Web.Controller.Prelude
import Network.HTTP.Types.Status (status503)
import Data.Aeson (object, (.=))
import IHP.ModelSupport (sqlExecDiscardResult)

-- | Responde 200 com @{"status":"ok"}@ quando o app alcança o banco, e 503
-- quando não alcança. Não exige login e não expõe dados.
instance Controller SaudeController where
    -- SQL cru de propósito: SELECT 1 não tem parâmetro nem resultado para tipar,
    -- então o typedSql (pedido no AGENTS.md para consultas da aplicação) não ajudaria.
    action SaudeAction =
        comResultado (noBanco (sqlExecDiscardResult "SELECT 1" ()))
            (\erro -> do
                registrarSeInterno erro
                renderJsonWithStatusCode status503 (object ["status" .= ("banco indisponível" :: Text)]))
            (\() -> renderJson (object ["status" .= ("ok" :: Text)]))
