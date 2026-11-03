module Web.Controller.Static where
import Web.Controller.Prelude
import Web.View.Static.Welcome

instance Controller StaticController where
    beforeAction = ensureIsUser

    action WelcomeAction = do
        matriculas <- carregarMatriculas
        cursos <- map cursoDeCourse <$> (query @Course |> orderBy #name |> fetch)
        let configuracao = getAppConfig @Configuracao
            filtros = lerFiltros (paramOrNothing "curso") (paramOrNothing "semestre") (paramOrNothing "situacao")
            painel = runReader (montarPainel cursos filtros matriculas) configuracao
        render WelcomeView { .. }
