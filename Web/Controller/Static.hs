module Web.Controller.Static where
import Web.Controller.Prelude
import Web.View.Static.Welcome

instance Controller StaticController where
    beforeAction = ensureIsUser

    action WelcomeAction = do
        matriculas <- carregarMatriculas
        alunos <- carregarAlunos
        cursos <- map cursoDeCourse <$> (query @Course |> orderBy #name |> fetch)
        let configuracao = configuracaoDaAplicacao
            filtros = lerFiltros (paramOrNothing "curso") (paramOrNothing "semestre") (paramOrNothing "situacao")
            painel = runReader (montarPainel cursos alunos filtros matriculas) configuracao
        render WelcomeView { .. }
