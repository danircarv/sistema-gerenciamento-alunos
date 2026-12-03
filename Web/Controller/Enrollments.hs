module Web.Controller.Enrollments where

import Web.Controller.Prelude
import Web.View.Enrollments.Index
import Web.View.Enrollments.New
import Web.View.Enrollments.Transfer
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
        opcoes <- opcoesDoFormulario
        render NewView { .. }

    action ShowEnrollmentAction { enrollmentId } = do
        enrollment <- fetch enrollmentId
        student <- fetch enrollment.studentId
        course <- fetch enrollment.courseId
        grades <- query @Grade
            |> filterWhere (#enrollmentId, enrollmentId)
            |> orderBy #createdAt
            |> fetch
        substituta <- traverse descreverLigada enrollment.replacedById
        anterior <- query @Enrollment
            |> filterWhere (#replacedById, Just enrollmentId)
            |> fetchOneOrNothing
            >>= traverse (descreverLigada . (.id))
        let matricula = matriculaDe student course enrollment grades
        render ShowView { .. }

    action NewTransferAction { enrollmentId } = do
        antiga <- fetch enrollmentId
        student <- fetch antiga.studentId
        course <- fetch antiga.courseId
        let enrollment = newRecord @Enrollment |> set #studentId antiga.studentId
        opcoes <- opcoesDoFormulario
        render TransferView { .. }

    action CreateTransferAction { enrollmentId } = do
        antiga <- fetch enrollmentId
        student <- fetch antiga.studentId
        course <- fetch antiga.courseId
        let nova = newRecord @Enrollment
                |> fill @'["courseId", "semester"]
                |> traduzirFalhas
        comResultado (trocarMatricula configuracaoDaAplicacao enrollmentId nova)
            (\erro -> do
                registrarSeInterno erro
                opcoes <- opcoesDoFormulario
                let enrollment = nova |> anexarErro erro
                render TransferView { .. })
            (\criada -> do
                setSuccessMessage "Matrícula trocada. A anterior foi encerrada e continua no histórico com as notas."
                redirectTo ShowEnrollmentAction { enrollmentId = criada.id })

    action CreateEnrollmentAction = do
        let enrollment = newRecord @Enrollment
                |> fill @'["studentId", "courseId", "semester"]
                |> traduzirFalhas
        comResultado (matricular configuracaoDaAplicacao enrollment)
            (\erro -> do
                registrarSeInterno erro
                opcoes <- opcoesDoFormulario
                render NewView { enrollment = enrollment |> anexarErro erro, .. })
            (\criada -> do
                setSuccessMessage "Matrícula criada"
                redirectTo ShowEnrollmentAction { enrollmentId = criada.id })

    action DeleteEnrollmentAction { enrollmentId } = do
        comResultado (excluirMatricula enrollmentId)
            (\erro -> do
                avisarErro erro
                redirectTo ShowEnrollmentAction { enrollmentId })
            (\() -> do
                setSuccessMessage "Matrícula excluída"
                redirectTo EnrollmentsAction)

opcoesDoFormulario :: (?modelContext :: ModelContext) => IO OpcoesDoFormulario
opcoesDoFormulario = do
    students <- query @Student |> orderBy #name |> fetch
    courses <- query @Course |> orderBy #name |> fetch
    sugestoesDeSemestre <- semestresSugeridos
    pure OpcoesDoFormulario { .. }

anexarErro :: ErroAplicacao -> Enrollment -> Enrollment
anexarErro erro = attachFailure #semester (mensagemDoErro erro)

descreverLigada :: (?modelContext :: ModelContext) => Id Enrollment -> IO MatriculaLigada
descreverLigada ligadaId = do
    ligada <- fetch ligadaId
    curso <- fetch ligada.courseId
    pure MatriculaLigada { idLigada = ligada.id, rotulo = curso.code <> " · " <> curso.name <> " · " <> ligada.semester }
