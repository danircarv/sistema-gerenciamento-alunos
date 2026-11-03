module Web.Controller.Enrollments where

import Web.Controller.Prelude
import Web.View.Enrollments.Index
import Web.View.Enrollments.New
import Web.View.Enrollments.Edit
import Web.View.Enrollments.Show

instance Controller EnrollmentsController where
    beforeAction = exigirAcesso Matriculas case ?theAction of
        EnrollmentsAction -> Ler
        ShowEnrollmentAction {} -> Ler
        _ -> Escrever

    action EnrollmentsAction = do
        enrollments <- query @Enrollment |> orderByDesc #createdAt |> fetch
        students <- query @Student |> fetch
        courses <- query @Course |> fetch
        grades <- query @Grade |> fetch
        let linhas =
                [ LinhaMatricula
                    { enrollment
                    , student
                    , course
                    , media = mediaPonderada (avaliacoesDaMatricula grades enrollment.id)
                    }
                | enrollment <- enrollments
                , student <- students, student.id == enrollment.studentId
                , course <- courses, course.id == enrollment.courseId
                ]
        render IndexView { .. }

    action NewEnrollmentAction = do
        let enrollment = newRecord
        (students, courses, sugestoesDeSemestre) <- opcoesDoFormulario
        render NewView { .. }

    action ShowEnrollmentAction { enrollmentId } = do
        enrollment <- fetch enrollmentId
        student <- fetch enrollment.studentId
        course <- fetch enrollment.courseId
        grades <- query @Grade
            |> filterWhere (#enrollmentId, enrollmentId)
            |> orderBy #createdAt
            |> fetch
        let matricula = matriculaDe student course enrollment grades
        render ShowView { .. }

    action EditEnrollmentAction { enrollmentId } = do
        enrollment <- fetch enrollmentId
        (students, courses, sugestoesDeSemestre) <- opcoesDoFormulario
        render EditView { .. }

    action UpdateEnrollmentAction { enrollmentId } = do
        enrollment <- fetch enrollmentId
        enrollment
            |> fill @'["studentId", "courseId", "semester"]
            |> pipelineDaMatricula
                (\enrollment -> do
                    (students, courses, sugestoesDeSemestre) <- opcoesDoFormulario
                    render EditView { .. })
                (\enrollment -> do
                    enrollment <- enrollment |> updateRecord
                    setSuccessMessage "Matrícula atualizada"
                    redirectTo ShowEnrollmentAction { .. })

    action CreateEnrollmentAction = do
        newRecord @Enrollment
            |> fill @'["studentId", "courseId", "semester"]
            |> pipelineDaMatricula
                (\enrollment -> do
                    (students, courses, sugestoesDeSemestre) <- opcoesDoFormulario
                    render NewView { .. })
                (\enrollment -> do
                    enrollment <- enrollment |> createRecord
                    setSuccessMessage "Matrícula criada"
                    redirectTo ShowEnrollmentAction { enrollmentId = enrollment.id })

    action DeleteEnrollmentAction { enrollmentId } = do
        enrollment <- fetch enrollmentId
        deleteRecord enrollment
        setSuccessMessage "Enrollment deleted"
        redirectTo EnrollmentsAction

opcoesDoFormulario :: (?modelContext :: ModelContext) => IO ([Student], [Course], [Text])
opcoesDoFormulario = do
    students <- query @Student |> orderBy #name |> fetch
    courses <- query @Course |> orderBy #name |> fetch
    sugestoes <- semestresSugeridos
    pure (students, courses, sugestoes)

-- | Liga o pipeline puro em CPS ao IHP: as duas continuações são as ações de
-- rejeitar (mostrar o formulário com o erro) e aceitar (gravar).
pipelineDaMatricula :: (?modelContext :: ModelContext, ?context :: ControllerContext) => (Enrollment -> IO r) -> (Enrollment -> IO r) -> Enrollment -> IO r
pipelineDaMatricula rejeitar aceitar enrollment = do
    outras <- query @Enrollment
        |> filterWhere (#studentId, enrollment.studentId)
        |> filterWhereNot (#id, enrollment.id)
        |> fetch
    let configuracao = getAppConfig @Configuracao
    processarMatricula
        configuracao.matriculasPorSemestre
        [PedidoMatricula { cursoPedido = outra.courseId, semestrePedido = outra.semester } | outra <- outras]
        PedidoMatricula { cursoPedido = enrollment.courseId, semestrePedido = enrollment.semester }
        (\erro -> rejeitar (enrollment |> attachFailure #semester (mensagemErroMatricula erro)))
        (\pedido -> aceitar (enrollment |> set #semester pedido.semestrePedido))
