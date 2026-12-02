module Web.View.Enrollments.Form where
import Web.View.Prelude

data OpcoesDoFormulario = OpcoesDoFormulario
    { students :: [Student]
    , courses :: [Course]
    , sugestoesDeSemestre :: [Text]
    }

renderSugestoes :: [Text] -> Html
renderSugestoes sugestoes = [hsx|<datalist id="semestres-sugeridos">{forEach sugestoes opcao}</datalist>|]
  where
    opcao semestre = [hsx|<option value={semestre}></option>|]

ajudaDoSemestre :: [Text] -> Text
ajudaDoSemestre sugestoes = "Próximos semestres: " <> intercalate ", " sugestoes
