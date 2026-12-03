module Web.Controller.Courses where

import Web.Controller.Prelude
import Web.View.Courses.Index
import Web.View.Courses.New
import Web.View.Courses.Edit
import Web.View.Courses.Show

instance Controller CoursesController where
    beforeAction = exigirAcesso Cursos case ?theAction of
        CoursesAction -> Ler
        ShowCourseAction {} -> Ler
        _ -> Escrever

    action CoursesAction = do
        courses <- query @Course |> orderBy #name |> fetch
        matriculas <- matriculasAtivas <$> carregarMatriculas
        let linhas = zip courses (resumoPorCurso (map cursoDeCourse courses) matriculas)
        render IndexView { .. }

    action NewCourseAction = do
        let course = newRecord
        render NewView { .. }

    action ShowCourseAction { courseId } = do
        course <- fetch courseId
        matriculas <- matriculasDoCurso course.code <$> carregarMatriculas
        let resumo = resumoDoCurso (matriculasAtivas matriculas) (cursoDeCourse course)
        render ShowView { .. }

    action EditCourseAction { courseId } = do
        course <- fetch courseId
        render EditView { .. }

    action UpdateCourseAction { courseId } = do
        course <- fetch courseId
        course
            |> buildCourse
            |> validarUnico #code "Este código já está cadastrado"
            >>= ifValid \case
                Left course -> render EditView { .. }
                Right course -> comResultado (salvar updateRecord course)
                    (\erro -> do
                        avisarErro erro
                        render EditView { .. })
                    (\_ -> do
                        setSuccessMessage "Curso atualizado"
                        redirectTo ShowCourseAction { .. })

    action CreateCourseAction = do
        let course = newRecord @Course
        course
            |> buildCourse
            |> validarUnico #code "Este código já está cadastrado"
            >>= ifValid \case
                Left course -> render NewView { .. }
                Right course -> comResultado (salvar createRecord course)
                    (\erro -> do
                        avisarErro erro
                        render NewView { .. })
                    (\_ -> do
                        setSuccessMessage "Curso cadastrado"
                        redirectTo CoursesAction)

    action DeleteCourseAction { courseId } = do
        comResultado (excluirCurso courseId)
            avisarErro
            (\() -> setSuccessMessage "Curso excluído")
        redirectTo CoursesAction

buildCourse :: (?request :: Request) => Course -> Course
buildCourse course = course
    |> fill @'["name", "code"]
    |> traduzirFalhas
    |> validateField #name (validarCom (validarNaoVazio "nome"))
    |> validateField #code (validarCom (validarNaoVazio "código"))
