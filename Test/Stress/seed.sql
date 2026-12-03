-- Base grande para o teste de estresse. Rode num banco com o schema aplicado e vazio.
-- Os tamanhos vêm de variáveis do psql: -v alunos=2000 -v cursos=40 -v por_aluno=4 -v notas=4
SELECT setseed(0.42);

INSERT INTO courses (name, code)
SELECT 'Curso ' || n, 'C' || lpad(n::text, 3, '0')
FROM generate_series(1, :cursos) AS n;

INSERT INTO students (name, email, registration_number)
SELECT 'Aluno ' || n, 'aluno' || n || '@stress.test', lpad((3000000 + n)::text, 7, '0')
FROM generate_series(1, :alunos) AS n;

-- Cada aluno em :por_aluno cursos diferentes; o passo 11 garante cursos distintos por aluno.
INSERT INTO enrollments (student_id, course_id, semester)
SELECT aluno.id, curso.id, CASE WHEN k % 2 = 0 THEN '2026.1' ELSE '2026.2' END
FROM (SELECT id, row_number() OVER (ORDER BY registration_number) AS n FROM students) AS aluno
CROSS JOIN generate_series(0, :por_aluno - 1) AS k
JOIN (SELECT id, row_number() OVER (ORDER BY code) - 1 AS i FROM courses) AS curso
    ON curso.i = (aluno.n * 7 + k * 11) % :cursos;

INSERT INTO grades (enrollment_id, description, value, weight)
SELECT matricula.id, 'Avaliação ' || g, round((2 + random() * 8)::numeric, 2)::double precision, (1 + g % 3)::double precision
FROM enrollments AS matricula
CROSS JOIN generate_series(1, :notas) AS g;

SELECT
    (SELECT count(*) FROM students) AS alunos,
    (SELECT count(*) FROM courses) AS cursos,
    (SELECT count(*) FROM enrollments) AS matriculas,
    (SELECT count(*) FROM grades) AS notas;
