module Application.Domain.Conversao
    ( alunoDeStudent
    , cursoDeCourse
    , avaliacaoDeGrade
    , avaliacoesDaMatricula
    , matriculaDe
    , montarMatriculas
    , OpcaoMatricula (..)
    , opcoesDeMatricula
    ) where

import IHP.Prelude
import IHP.ModelSupport (Id)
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

montarMatriculas :: [Student] -> [Course] -> [Enrollment] -> [Grade] -> [Matricula]
montarMatriculas students courses enrollments grades = concatMap montar enrollments
  where
    montar enrollment =
        [ matriculaDe student course enrollment grades
        | student <- filter (\student -> student.id == enrollment.studentId) students
        , course <- filter (\course -> course.id == enrollment.courseId) courses
        ]

-- | Uma matrícula como opção de formulário: "Aluno · Curso · Semestre".
data OpcaoMatricula = OpcaoMatricula { matriculaDaOpcao :: Enrollment, rotuloDaOpcao :: Text }

opcoesDeMatricula :: [Student] -> [Course] -> [Enrollment] -> [OpcaoMatricula]
opcoesDeMatricula students courses enrollments =
    [ OpcaoMatricula { matriculaDaOpcao = enrollment, rotuloDaOpcao = student.name <> " · " <> course.code <> " · " <> enrollment.semester }
    | enrollment <- enrollments
    , student <- students, student.id == enrollment.studentId
    , course <- courses, course.id == enrollment.courseId
    ]
