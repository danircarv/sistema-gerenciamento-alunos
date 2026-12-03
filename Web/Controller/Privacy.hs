module Web.Controller.Privacy where

import Web.Controller.Prelude
import Web.View.Privacy.Show

-- | O aviso de privacidade é público: quem precisa lê-lo é o aluno, que não tem login.
instance Controller PrivacyController where
    action PrivacyAction = render ShowView
