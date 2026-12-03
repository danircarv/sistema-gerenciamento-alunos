module Web.Controller.Grades where

import Web.Controller.Prelude
import Web.View.Grades.Index
import Web.View.Grades.New
import Web.View.Grades.Edit
import Web.View.Grades.Show

instance Controller GradesController where
    beforeAction = exigirAcesso Notas case ?theAction of
        GradesAction -> Ler
        ShowGradeAction {} -> Ler
        _ -> Escrever

    action GradesAction = do
        pagina <- paginaPedida <$> (query @Grade |> fetchCount)
        grades <- query @Grade
            |> orderByDesc #createdAt
            |> naPagina pagina
            |> fetch
        opcoes <- query @Enrollment |> filterWhereIn (#id, map (.enrollmentId) grades) |> fetch >>= opcoesPara
        render IndexView { .. }

    action NewGradeAction = do
        let grade = case paramOrNothing "enrollmentId" of
                Just enrollmentId -> newRecord @Grade |> set #enrollmentId enrollmentId
                Nothing -> newRecord @Grade
        opcoes <- matriculasAtivasParaNota
        render NewView { .. }

    action ShowGradeAction { gradeId } = do
        grade <- fetch gradeId
        opcoes <- fetch grade.enrollmentId >>= opcoesPara . pure
        render ShowView { .. }

    action EditGradeAction { gradeId } = do
        grade <- fetch gradeId
        opcoes <- matriculasAtivasParaNota
        render EditView { .. }

    action UpdateGradeAction { gradeId } = do
        grade <- fetch gradeId
        opcoes <- matriculasAtivasParaNota
        grade
            |> buildGrade
            |> ifValid \case
                Left grade -> render EditView { .. }
                Right grade -> comResultado (naMatriculaAtiva grade.enrollmentId (updateRecord grade))
                    (\erro -> render EditView { grade = grade |> attachFailure #enrollmentId (mensagemDoErro erro), .. })
                    (\grade -> do
                        setSuccessMessage "Nota atualizada"
                        redirectTo ShowEnrollmentAction { enrollmentId = grade.enrollmentId })

    action CreateGradeAction = do
        opcoes <- matriculasAtivasParaNota
        newRecord @Grade
            |> buildGrade
            |> ifValid \case
                Left grade -> render NewView { .. }
                Right grade -> comResultado (naMatriculaAtiva grade.enrollmentId (createRecord grade))
                    (\erro -> render NewView { grade = grade |> attachFailure #enrollmentId (mensagemDoErro erro), .. })
                    (\grade -> do
                        setSuccessMessage "Nota lançada"
                        redirectTo ShowEnrollmentAction { enrollmentId = grade.enrollmentId })

    action DeleteGradeAction { gradeId } = do
        grade <- fetch gradeId
        comResultado (naMatriculaAtiva grade.enrollmentId (deleteRecord grade))
            (\erro -> setErrorMessage (mensagemDoErro erro))
            (\() -> setSuccessMessage "Nota excluída")
        redirectTo ShowEnrollmentAction { enrollmentId = grade.enrollmentId }

buildGrade :: (?request :: Request) => Grade -> Grade
buildGrade grade = grade
    |> fill @'["enrollmentId", "description", "value", "weight"]
    |> traduzirFalhas
    |> validateField #description (validarCom (validarNaoVazio "descrição"))
    |> validateField #value (validarCom validarNota)
    |> validateField #weight (validarCom validarPeso)

-- | Rótulos "Aluno · Curso · Semestre" só das matrículas pedidas.
opcoesPara :: (?modelContext :: ModelContext) => [Enrollment] -> IO [OpcaoMatricula]
opcoesPara enrollments = opcoesDeMatricula
    <$> (query @Student |> filterWhereIn (#id, map (.studentId) enrollments) |> fetch)
    <*> (query @Course |> filterWhereIn (#id, map (.courseId) enrollments) |> fetch)
    <*> pure enrollments

matriculasAtivasParaNota :: (?modelContext :: ModelContext) => IO [OpcaoMatricula]
matriculasAtivasParaNota =
    query @Enrollment |> filterWhere (#status, Ativa) |> fetch >>= fmap (sortOn (.rotuloDaOpcao)) . opcoesPara
