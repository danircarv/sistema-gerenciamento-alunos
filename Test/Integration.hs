-- | Testes de integração: as operações de Application.Operacoes contra um
-- PostgreSQL de verdade, com o schema do projeto e as restrições do banco.
--
-- O `nix flake check` sobe um PostgreSQL vazio e exporta DATABASE_URL. Este
-- programa cria nesse servidor um banco separado ('bancoDeTeste'), carrega
-- Application/Schema.sql com o psql e esvazia as tabelas antes de cada caso,
-- para que um caso não dependa do outro. Como o banco é separado, rodar os
-- testes com o `devenv up` ligado não apaga os dados de desenvolvimento.
module Main where

import Test.Hspec
import IHP.ControllerPrelude
import IHP.ModelSupport
import System.Environment (lookupEnv)
import System.Process (callProcess)
import Generated.Types
import Application.Domain.Configuracao (Configuracao (..), configuracaoPadrao)
import Application.Domain.Erros
import Application.Domain.Exclusao (ErroExclusao (..))
import Application.Domain.PipelineMatricula (ErroMatricula (..))
import Application.Operacoes

main :: IO ()
main = do
    databaseUrl <- lookupEnv "DATABASE_URL" >>= \case
        Just url -> pure url
        Nothing -> error "DATABASE_URL não definida. Rode `devenv up` antes ou use `nix flake check --impure`."
    urlDeTeste <- prepararBancoDeTeste databaseUrl
    withModelContext (cs urlDeTeste) noopLogger \modelContext -> do
        let ?modelContext = modelContext
        hspec (before_ (limparBanco urlDeTeste) testes)

bancoDeTeste :: String
bancoDeTeste = "app_teste_integracao"

-- | Recria o banco de teste do zero e devolve a URL que aponta para ele.
-- Na URL do libpq, o parâmetro dbname da query substitui o banco do caminho.
prepararBancoDeTeste :: String -> IO String
prepararBancoDeTeste databaseUrl = do
    psql databaseUrl ["-c", "DROP DATABASE IF EXISTS " <> bancoDeTeste, "-c", "CREATE DATABASE " <> bancoDeTeste]
    let urlDeTeste = databaseUrl <> (if '?' `elem` databaseUrl then "&" else "?") <> "dbname=" <> bancoDeTeste
    carregarSchema urlDeTeste
    pure urlDeTeste

psql :: String -> [String] -> IO ()
psql databaseUrl argumentos = callProcess "psql" ([databaseUrl, "--quiet", "-v", "ON_ERROR_STOP=1"] <> argumentos)

-- | O schema usa uuid_generate_v4(). Se a extensão uuid-ossp não estiver
-- instalada no Postgres do teste, a função é criada sobre gen_random_uuid().
carregarSchema :: String -> IO ()
carregarSchema databaseUrl = do
    psql databaseUrl ["-c", "DO $$ BEGIN CREATE EXTENSION IF NOT EXISTS \"uuid-ossp\"; "
        <> "EXCEPTION WHEN OTHERS THEN "
        <> "CREATE OR REPLACE FUNCTION uuid_generate_v4() RETURNS uuid AS 'SELECT gen_random_uuid()' LANGUAGE sql; "
        <> "END $$;"]
    psql databaseUrl ["-f", "Application/Schema.sql"]

limparBanco :: String -> IO ()
limparBanco databaseUrl = psql databaseUrl ["-c", "TRUNCATE users, students, courses, enrollments, grades CASCADE"]

-- Fábricas de registros ------------------------------------------------------

criarAluno :: (?modelContext :: ModelContext) => Text -> Text -> IO Student
criarAluno nome ra = newRecord @Student
    |> set #name nome
    |> set #email (nome <> "@escola.com")
    |> set #registrationNumber ra
    |> createRecord

criarCurso :: (?modelContext :: ModelContext) => Text -> IO Course
criarCurso codigo = newRecord @Course |> set #code codigo |> set #name ("Curso " <> codigo) |> createRecord

pedidoDeMatricula :: Student -> Course -> Text -> Enrollment
pedidoDeMatricula aluno curso semestre = newRecord @Enrollment
    |> set #studentId aluno.id
    |> set #courseId curso.id
    |> set #semester semestre

novaNota :: Enrollment -> Double -> Grade
novaNota matricula valor = newRecord @Grade
    |> set #enrollmentId matricula.id
    |> set #description "P1"
    |> set #value valor
    |> set #weight 1

criarUsuario :: (?modelContext :: ModelContext) => Text -> UserRole -> IO User
criarUsuario email papel = newRecord @User
    |> set #name email
    |> set #email email
    |> set #passwordHash "hash-de-teste"
    |> set #role_ papel
    |> createRecord

-- Execução das operações -----------------------------------------------------

-- | O erro da operação, ou 'Nothing' quando ela deu certo.
erroDe :: Operacao a -> IO (Maybe ErroAplicacao)
erroDe operacao = either Just (const Nothing) <$> executar operacao

-- | O resultado da operação; falha o teste se ela devolver 'Left'.
esperarSucesso :: Operacao a -> IO a
esperarSucesso operacao = executar operacao >>= \case
    Right valor -> pure valor
    Left erro -> do
        expectationFailure ("a operação deveria dar certo, mas falhou com " <> cs (tshow erro))
        error "inalcançável"

quantos :: IO [registro] -> IO Int
quantos = fmap length

testes :: (?modelContext :: ModelContext) => Spec
testes = do
    describe "Banco" do
        it "executa uma consulta" do
            sqlExecDiscardResult "SELECT 1" ()

    describe "noBanco: restrições do banco viram Left com mensagem em português" do
        it "RA fora do formato é recusado pela CHECK do banco" do
            erro <- erroDe (salvar createRecord (newRecord @Student
                |> set #name "Ana" |> set #email "ana@escola.com" |> set #registrationNumber "12"))
            erro `shouldBe` Just (RestricaoDoBanco "students_registration_number_format")
            fmap mensagemDoErro erro `shouldBe` Just "O RA deve ter 7 dígitos"
        it "e-mail repetido é recusado pela UNIQUE" do
            _ <- criarAluno "ana" "2026001"
            erro <- erroDe (salvar createRecord (newRecord @Student
                |> set #name "Outra" |> set #email "ana@escola.com" |> set #registrationNumber "2026002"))
            erro `shouldBe` Just (RestricaoDoBanco "students_email_key")
        it "nota fora de 0 a 10 é recusada mesmo se passar pelo formulário" do
            aluno <- criarAluno "ana" "2026001"
            curso <- criarCurso "PF101"
            matricula <- esperarSucesso (matricular configuracaoPadrao (pedidoDeMatricula aluno curso "2026.2"))
            erroDe (salvar createRecord (novaNota matricula 11)) `shouldReturn` Just (RestricaoDoBanco "grades_value_range")
        it "registro inexistente vira NaoEncontrado em vez de exceção" do
            erroDe (excluirAluno (textToId "00000000-0000-0000-0000-000000000000")) `shouldReturn` Just (NaoEncontrado "registro")

    describe "matricular" do
        it "cria a matrícula com o semestre normalizado" do
            aluno <- criarAluno "ana" "2026001"
            curso <- criarCurso "PF101"
            criada <- esperarSucesso (matricular configuracaoPadrao (pedidoDeMatricula aluno curso " 2026.2 "))
            criada.semester `shouldBe` "2026.2"
            criada.status `shouldBe` Ativa
        it "recusa repetir aluno, curso e semestre antes de chegar ao banco" do
            aluno <- criarAluno "ana" "2026001"
            curso <- criarCurso "PF101"
            _ <- esperarSucesso (matricular configuracaoPadrao (pedidoDeMatricula aluno curso "2026.2"))
            erroDe (matricular configuracaoPadrao (pedidoDeMatricula aluno curso "2026.2"))
                `shouldReturn` Just (ErroDeMatricula JaMatriculado)
        it "respeita o limite configurado de matrículas por semestre" do
            aluno <- criarAluno "ana" "2026001"
            pf <- criarCurso "PF101"
            bd <- criarCurso "BD201"
            let umaPorSemestre = configuracaoPadrao { matriculasPorSemestre = 1 }
            _ <- esperarSucesso (matricular umaPorSemestre (pedidoDeMatricula aluno pf "2026.2"))
            erroDe (matricular umaPorSemestre (pedidoDeMatricula aluno bd "2026.2"))
                `shouldReturn` Just (ErroDeMatricula (LimiteDoSemestre 1))
            quantos (query @Enrollment |> fetch) `shouldReturn` 1

    describe "trocarMatricula (transação)" do
        it "encerra a antiga, liga à nova e mantém as notas no histórico" do
            aluno <- criarAluno "ana" "2026001"
            pf <- criarCurso "PF101"
            bd <- criarCurso "BD201"
            antiga <- esperarSucesso (matricular configuracaoPadrao (pedidoDeMatricula aluno pf "2026.2"))
            _ <- esperarSucesso (naMatriculaAtiva antiga.id (createRecord (novaNota antiga 8)))
            nova <- esperarSucesso (trocarMatricula configuracaoPadrao antiga.id (pedidoDeMatricula aluno bd "2026.2"))
            encerrada <- fetch antiga.id
            encerrada.status `shouldBe` Encerrada
            encerrada.replacedById `shouldBe` Just nova.id
            isJust encerrada.closedAt `shouldBe` True
            quantos (query @Grade |> fetch) `shouldReturn` 1
        it "a troca conta a vaga da matrícula substituída, então cabe no limite" do
            aluno <- criarAluno "ana" "2026001"
            pf <- criarCurso "PF101"
            bd <- criarCurso "BD201"
            let umaPorSemestre = configuracaoPadrao { matriculasPorSemestre = 1 }
            antiga <- esperarSucesso (matricular umaPorSemestre (pedidoDeMatricula aluno pf "2026.2"))
            _ <- esperarSucesso (trocarMatricula umaPorSemestre antiga.id (pedidoDeMatricula aluno bd "2026.2"))
            quantos (query @Enrollment |> fetch) `shouldReturn` 2
        it "matrícula encerrada não pode ser trocada de novo" do
            aluno <- criarAluno "ana" "2026001"
            pf <- criarCurso "PF101"
            bd <- criarCurso "BD201"
            es <- criarCurso "ES110"
            antiga <- esperarSucesso (matricular configuracaoPadrao (pedidoDeMatricula aluno pf "2026.2"))
            _ <- esperarSucesso (trocarMatricula configuracaoPadrao antiga.id (pedidoDeMatricula aluno bd "2026.2"))
            erroDe (trocarMatricula configuracaoPadrao antiga.id (pedidoDeMatricula aluno es "2026.2"))
                `shouldReturn` Just (ErroDeMatricula MatriculaEncerrada)

    describe "emTransacao" do
        it "um Left no meio desfaz o que já tinha sido gravado" do
            erro <- erroDe (emTransacao do
                _ <- noBanco (criarCurso "PF101")
                falhar (NaoEncontrado "forçado") :: Operacao ())
            erro `shouldBe` Just (NaoEncontrado "forçado")
            quantos (query @Course |> fetch) `shouldReturn` 0
        it "uma restrição violada no meio também desfaz tudo" do
            erro <- erroDe (emTransacao do
                _ <- noBanco (criarCurso "PF101")
                noBanco (criarCurso "PF101"))
            erro `shouldBe` Just (RestricaoDoBanco "courses_code_key")
            quantos (query @Course |> fetch) `shouldReturn` 0

    describe "naMatriculaAtiva" do
        it "não lança nota em matrícula encerrada" do
            aluno <- criarAluno "ana" "2026001"
            pf <- criarCurso "PF101"
            bd <- criarCurso "BD201"
            antiga <- esperarSucesso (matricular configuracaoPadrao (pedidoDeMatricula aluno pf "2026.2"))
            _ <- esperarSucesso (trocarMatricula configuracaoPadrao antiga.id (pedidoDeMatricula aluno bd "2026.2"))
            erroDe (naMatriculaAtiva antiga.id (createRecord (novaNota antiga 9)))
                `shouldReturn` Just (ErroDeMatricula MatriculaEncerrada)
            quantos (query @Grade |> fetch) `shouldReturn` 0

    describe "exclusões protegem o histórico" do
        it "curso com matrícula não é excluído; sem matrícula, é" do
            aluno <- criarAluno "ana" "2026001"
            pf <- criarCurso "PF101"
            vazio <- criarCurso "ALG100"
            _ <- esperarSucesso (matricular configuracaoPadrao (pedidoDeMatricula aluno pf "2026.2"))
            erroDe (excluirCurso pf.id) `shouldReturn` Just (ErroDeExclusao (PossuiMatriculas "o curso" 1))
            erroDe (excluirCurso vazio.id) `shouldReturn` Nothing
            quantos (query @Course |> fetch) `shouldReturn` 1
        it "aluno com matrícula não é excluído" do
            aluno <- criarAluno "ana" "2026001"
            pf <- criarCurso "PF101"
            _ <- esperarSucesso (matricular configuracaoPadrao (pedidoDeMatricula aluno pf "2026.2"))
            erroDe (excluirAluno aluno.id) `shouldReturn` Just (ErroDeExclusao (PossuiMatriculas "o aluno" 1))
            quantos (query @Student |> fetch) `shouldReturn` 1
        it "matrícula com nota ou encerrada não é excluída" do
            aluno <- criarAluno "ana" "2026001"
            pf <- criarCurso "PF101"
            bd <- criarCurso "BD201"
            comNota <- esperarSucesso (matricular configuracaoPadrao (pedidoDeMatricula aluno pf "2026.2"))
            _ <- esperarSucesso (naMatriculaAtiva comNota.id (createRecord (novaNota comNota 7)))
            erroDe (excluirMatricula comNota.id) `shouldReturn` Just (ErroDeExclusao (PossuiNotas 1))
            _ <- esperarSucesso (trocarMatricula configuracaoPadrao comNota.id (pedidoDeMatricula aluno bd "2026.2"))
            erroDe (excluirMatricula comNota.id) `shouldReturn` Just (ErroDeExclusao HistoricoProtegido)
        it "usuário não exclui a si mesmo nem o último administrador" do
            admin <- criarUsuario "admin@escola.com" Admin
            professor <- criarUsuario "prof@escola.com" Professor
            erroDe (excluirUsuario admin.id admin.id) `shouldReturn` Just (ErroDeExclusao ProprioUsuario)
            erroDe (excluirUsuario professor.id admin.id) `shouldReturn` Just (ErroDeExclusao UltimoAdministrador)
            erroDe (excluirUsuario admin.id professor.id) `shouldReturn` Nothing
            quantos (query @User |> fetch) `shouldReturn` 1
