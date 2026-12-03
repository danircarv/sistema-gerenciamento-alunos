module Application.Domain.Conversao
    ( alunoDeStudent
    , cursoDeCourse
    , avaliacaoDeGrade
    , avaliacoesDaMatricula
    , matriculaDe
    , montarMatriculas
    , indicePorId
    , notasPorMatricula
    , OpcaoMatricula (..)
    , opcoesDeMatricula
    ) where

import IHP.Prelude
import IHP.ModelSupport (Id)
import qualified Data.Map.Strict as Map
import Generated.Types
import Application.Domain.Types

alunoDeStudent :: Student -> Aluno
alunoDeStudent student = Aluno
    { nomeAluno = student.name
    , emailAluno = student.email
    , ra = student.registrationNumber
    }

cursoDeCourse :: Course -> Curso
cursoDeCourse course = Curso
    { codigoCurso = course.code
    , nomeCurso = course.name
    }

avaliacaoDeGrade :: Grade -> Avaliacao
avaliacaoDeGrade grade = Avaliacao
    { descricao = grade.description
    , nota = grade.value
    , peso = grade.weight
    }

avaliacoesDaMatricula :: [Grade] -> Id Enrollment -> [Avaliacao]
avaliacoesDaMatricula grades enrollmentId =
    [avaliacaoDeGrade grade | grade <- grades, grade.enrollmentId == enrollmentId]

matriculaDe :: Student -> Course -> Enrollment -> [Grade] -> Matricula
matriculaDe student course enrollment grades = Matricula
    { aluno = alunoDeStudent student
    , curso = cursoDeCourse course
    , semestre = enrollment.semester
    , estado = enrollment.status
    , avaliacoes = avaliacoesDaMatricula grades enrollment.id
    }

-- | Junta matrícula, aluno, curso e notas. Os índices por id evitam percorrer as
-- listas inteiras para cada matrícula: a versão anterior, com 'filter', fazia
-- matrículas × notas comparações e levava 10 s no teste de estresse.
montarMatriculas :: [Student] -> [Course] -> [Enrollment] -> [Grade] -> [Matricula]
montarMatriculas students courses enrollments grades = concatMap montar enrollments
  where
    alunos = indicePorId students
    cursos = indicePorId courses
    notas = notasPorMatricula grades
    montar enrollment = maybeToList do
        student <- Map.lookup enrollment.studentId alunos
        course <- Map.lookup enrollment.courseId cursos
        pure (matriculaDe student course enrollment (Map.findWithDefault [] enrollment.id notas))

indicePorId :: (HasField "id" registro (Id registro), Ord (Id registro)) => [registro] -> Map.Map (Id registro) registro
indicePorId registros = Map.fromList [(registro.id, registro) | registro <- registros]

-- | Agrupa as notas por matrícula numa única passada, mantendo a ordem original.
notasPorMatricula :: [Grade] -> Map.Map (Id Enrollment) [Grade]
notasPorMatricula grades = Map.fromListWith (flip (<>)) [(grade.enrollmentId, [grade]) | grade <- grades]

-- | Uma matrícula como opção de formulário: "Aluno · Curso · Semestre".
data OpcaoMatricula = OpcaoMatricula { matriculaDaOpcao :: Enrollment, rotuloDaOpcao :: Text }

opcoesDeMatricula :: [Student] -> [Course] -> [Enrollment] -> [OpcaoMatricula]
opcoesDeMatricula students courses enrollments =
    [ OpcaoMatricula { matriculaDaOpcao = enrollment, rotuloDaOpcao = student.name <> " · " <> course.code <> " · " <> enrollment.semester }
    | enrollment <- enrollments
    , Just student <- [Map.lookup enrollment.studentId alunos]
    , Just course <- [Map.lookup enrollment.courseId cursos]
    ]
  where
    alunos = indicePorId students
    cursos = indicePorId courses
