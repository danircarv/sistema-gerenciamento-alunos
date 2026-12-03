module Web.Controller.Enrollments where

import Web.Controller.Prelude
import Data.Traversable (traverse)
import qualified Data.Map.Strict as Map
import Web.View.Enrollments.Index
import Web.View.Enrollments.Form
import Web.View.Enrollments.New
import Web.View.Enrollments.Transfer
import Web.View.Enrollments.Show

instance Controller EnrollmentsController where
    beforeAction = exigirAcesso Matriculas case ?theAction of
        EnrollmentsAction -> Ler
        ShowEnrollmentAction {} -> Ler
        _ -> Escrever

    action EnrollmentsAction = do
        pagina <- paginaPedida <$> (query @Enrollment |> fetchCount)
        enrollments <- query @Enrollment
            |> orderByDesc #createdAt
            |> naPagina pagina
            |> fetch
        students <- query @Student |> filterWhereIn (#id, map (.studentId) enrollments) |> fetch
        courses <- query @Course |> filterWhereIn (#id, map (.courseId) enrollments) |> fetch
        grades <- query @Grade |> filterWhereIn (#enrollmentId, map (.id) enrollments) |> fetch
        let alunos = indicePorId students
            cursos = indicePorId courses
            notas = notasPorMatricula grades
            linhas =
                [ LinhaMatricula
                    { enrollment
                    , student
                    , course
                    , media = mediaPonderada (map avaliacaoDeGrade (Map.findWithDefault [] enrollment.id notas))
                    }
                | enrollment <- enrollments
                , Just student <- [Map.lookup enrollment.studentId alunos]
                , Just course <- [Map.lookup enrollment.courseId cursos]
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
                opcoes <- opcoesDoFormulario
                render NewView { enrollment = enrollment |> anexarErro erro, .. })
            (\criada -> do
                setSuccessMessage "Matrícula criada"
                redirectTo ShowEnrollmentAction { enrollmentId = criada.id })

    action DeleteEnrollmentAction { enrollmentId } = do
        enrollment <- fetch enrollmentId
        deleteRecord enrollment
        setSuccessMessage "Matrícula excluída"
        redirectTo EnrollmentsAction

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
