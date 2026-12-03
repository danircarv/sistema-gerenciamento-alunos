-- Initializing testing

module Main where

import Test.Hspec
import IHP.ControllerPrelude
import IHP.ModelSupport (withModelContext)
import Control.Concurrent.Async (forConcurrently)
import Control.Exception (finally)
import qualified Data.ByteString as ByteString
import qualified Data.Text as Text
import qualified Data.UUID as UUID
import Data.UUID.V4 (nextRandom)
import Data.Word (Word8)
import System.Environment (lookupEnv)
import System.Process (callProcess)
import Generated.Types
import Application.Helper.Controller

-- | Roda contra um banco criado só para o teste, no mesmo servidor de
-- DATABASE_URL, com o schema da aplicação. O banco é apagado no fim, então
-- o teste nunca toca nos dados de desenvolvimento.
main :: IO ()
main = do
    urlBase <- lookupEnv "DATABASE_URL" >>= \case
        Just url -> pure (cs url)
        Nothing -> error "DATABASE_URL não definida. Rode `devenv up` antes ou use `nix flake check`."
    sufixo <- Text.take 8 . Text.filter (/= '-') . tshow <$> nextRandom
    let nomeDoBanco = "integracao_" <> sufixo
        urlDoTeste = comBanco nomeDoBanco urlBase
    psql urlBase ["-c", "CREATE DATABASE " <> nomeDoBanco]
    let rodar = do
            psql urlDoTeste ["-c", "CREATE EXTENSION IF NOT EXISTS \"uuid-ossp\""]
            psql urlDoTeste ["-f", "Application/Schema.sql"]
            withModelContext (cs urlDoTeste) noopLogger \modelContext -> do
                let ?modelContext = modelContext
                hspec testes
    rodar `finally` psql urlBase ["-c", "DROP DATABASE IF EXISTS " <> nomeDoBanco <> " WITH (FORCE)"]

psql :: Text -> [Text] -> IO ()
psql url argumentos = callProcess "psql" (map cs (["-q", "-v", "ON_ERROR_STOP=1", url] <> argumentos))

-- | Troca o nome do banco numa URL como @postgresql:///app?host=/tmp/pg@.
comBanco :: Text -> Text -> Text
comBanco nome url = Text.dropWhileEnd (/= '/') caminho <> nome <> parametros
  where
    (caminho, parametros) = Text.breakOn "?" url

novoAluno :: (?modelContext :: ModelContext) => Text -> IO Student
novoAluno ra = newRecord @Student
    |> set #name ("Aluno " <> ra)
    |> set #email ("aluno" <> ra <> "@teste.com")
    |> set #registrationNumber ra
    |> createRecord

novoCurso :: (?modelContext :: ModelContext) => Text -> IO Course
novoCurso codigo = newRecord @Course |> set #name ("Curso " <> codigo) |> set #code codigo |> createRecord

pedidoDe :: Student -> Course -> Text -> Enrollment
pedidoDe student course semestre = newRecord @Enrollment
    |> set #studentId student.id
    |> set #courseId course.id
    |> set #semester semestre

matricularOuFalhar :: (?modelContext :: ModelContext) => Configuracao -> Enrollment -> IO Enrollment
matricularOuFalhar configuracao pedido = executar (matricular configuracao pedido) >>= \case
    Right criada -> pure criada
    Left erro -> expectationFailure (cs (mensagemDoErro erro)) >> error "inalcançável"

chaveDeTeste :: ChaveDeCriptografia
chaveDeTeste = either (error . cs) (\chave -> chave) (lerChave "RBpYSXuyVPOkxYzhQNsC/8kc34Dk/OgNUefPU7r7Oik=")

-- | CPF cifrado do jeito que ficava gravado antes de existir o índice.
cpfCifrado :: Word8 -> Text -> Text
cpfCifrado byteDoNonce cpf =
    fromMaybe (error "falha ao cifrar") (cifrarComNonce chaveDeTeste (ByteString.replicate tamanhoDoNonce byteDoNonce) cpf)

novoAdministrador :: (?modelContext :: ModelContext) => IO User
novoAdministrador = newRecord @User
    |> set #name "Administrador de teste"
    |> set #email "admin@teste.com"
    |> set #passwordHash "nao-usado"
    |> set #role_ Admin
    |> createRecord

headDe :: [a] -> a
headDe (primeiro : _) = primeiro
headDe [] = error "lista vazia"

notaDe :: Enrollment -> Double -> Grade
notaDe enrollment valor = newRecord @Grade
    |> set #enrollmentId enrollment.id
    |> set #description "Prova"
    |> set #value valor
    |> set #weight 1

testes :: (?modelContext :: ModelContext) => Spec
testes = do
    describe "LGPD" do
        it "anonimizar apaga os dados pessoais, mantém as notas e registra quem fez" do
            admin <- novoAdministrador
            student <- novoAluno "1000060"
                >>= updateRecord . set #cpf (Just (cpfCifrado 3 "12345678909")) . set #cpfHash (indiceDoCpf chaveDeTeste (Just "12345678909"))
            course <- novoCurso "LGPD1"
            enrollment <- matricularOuFalhar configuracaoPadrao (pedidoDe student course "2026.2")
            _ <- createRecord (notaDe enrollment 8)
            Right anonimo <- executar (anonimizarAluno admin.id student.id)
            anonimo.name `shouldBe` "Aluno anonimizado"
            anonimo.registrationNumber `shouldBe` "ANON-" <> Text.take 8 (Text.filter (/= '-') (UUID.toText (unpackId student.id)))
            (anonimo.cpf, anonimo.cpfHash) `shouldBe` (Nothing, Nothing)
            isJust anonimo.anonymizedAt `shouldBe` True
            notas <- query @Grade |> filterWhere (#enrollmentId, enrollment.id) |> fetchCount
            notas `shouldBe` 1
            eventos <- query @AuditEvent |> filterWhere (#studentId, Just (unpackId student.id)) |> fetch
            map (\evento -> (evento.action, evento.userId)) eventos `shouldBe` [(AnonimizarAluno, unpackId admin.id)]
            outro <- novoAluno "1000061"
            liberado <- executar (noBanco (outro |> set #cpfHash (indiceDoCpf chaveDeTeste (Just "12345678909")) |> updateRecord))
            either (const False) (const True) liberado `shouldBe` True
        it "o banco recusa CPF em aluno anonimizado" do
            admin <- fetchOne (query @User)
            student <- novoAluno "1000062"
            Right anonimo <- executar (anonimizarAluno admin.id student.id)
            resultado <- executar (noBanco (anonimo |> set #cpf (Just "qualquer") |> updateRecord))
            resultado `shouldBe` Left (RestricaoDoBanco "students_anonymized_without_cpf")
    describe "constraints do banco viram erros da aplicação" do
        it "nota fora de 0 a 10" do
            student <- novoAluno "1000001"
            course <- novoCurso "INT1"
            enrollment <- matricularOuFalhar configuracaoPadrao (pedidoDe student course "2026.2")
            resultado <- executar (noBanco (createRecord (notaDe enrollment 15)))
            resultado `shouldBe` Left (RestricaoDoBanco "grades_value_range")
        it "e-mail repetido e RA fora do formato" do
            _ <- novoAluno "1000002"
            repetido <- executar (noBanco (newRecord @Student
                |> set #name "Outro" |> set #email "aluno1000002@teste.com" |> set #registrationNumber "1000003"
                |> createRecord))
            repetido `shouldBe` Left (RestricaoDoBanco "students_email_key")
            raInvalido <- executar (noBanco (newRecord @Student
                |> set #name "Outro" |> set #email "outro@teste.com" |> set #registrationNumber "12"
                |> createRecord))
            raInvalido `shouldBe` Left (RestricaoDoBanco "students_registration_number_format")
        it "CPF repetido, mesmo escrito com outra pontuação" do
            primeiro <- novoAluno "1000005"
            _ <- primeiro |> set #cpfHash (indiceDoCpf chaveDeTeste (Just "529.982.247-25")) |> updateRecord
            segundo <- novoAluno "1000006"
            repetido <- executar (noBanco (segundo |> set #cpfHash (indiceDoCpf chaveDeTeste (Just "52998224725")) |> updateRecord))
            repetido `shouldBe` Left (RestricaoDoBanco "students_cpf_hash_key")
            mensagemDoErro (RestricaoDoBanco "students_cpf_hash_key") `shouldBe` "Este CPF já está cadastrado"
        it "CPFs gravados antes do índice são indexados e o repetido é apontado" do
            primeiro <- novoAluno "1000007" >>= updateRecord . set #cpf (Just (cpfCifrado 1 "11144477735"))
            segundo <- novoAluno "1000008" >>= updateRecord . set #cpf (Just (cpfCifrado 2 "11144477735"))
            repetidos <- indexarCpfsAntigos chaveDeTeste
            map (.id) repetidos `shouldBe` [segundo.id]
            indexado <- fetch primeiro.id
            indexado.cpfHash `shouldBe` indiceDoCpf chaveDeTeste (Just "11144477735")
            indexarCpfsAntigos chaveDeTeste >>= (`shouldBe` [segundo.id]) . map (.id)
        it "matrícula encerrada sem data de encerramento" do
            student <- novoAluno "1000004"
            course <- novoCurso "INT2"
            resultado <- executar (noBanco (pedidoDe student course "2026.2" |> set #status Encerrada |> createRecord))
            resultado `shouldBe` Left (RestricaoDoBanco "enrollments_closed_when_encerrada")
        it "registro inexistente vira NaoEncontrado em vez de exceção" do
            idAleatorio <- Id <$> nextRandom
            resultado <- executar (noBanco (fetch (idAleatorio :: Id Student)))
            resultado `shouldBe` Left (NaoEncontrado "registro")

    describe "matrícula passa pelo pipeline em CPS" do
        it "normaliza o semestre e recusa a duplicada" do
            student <- novoAluno "1000010"
            course <- novoCurso "INT3"
            criada <- matricularOuFalhar configuracaoPadrao (pedidoDe student course " 2026.2 ")
            criada.semester `shouldBe` "2026.2"
            duplicada <- executar (matricular configuracaoPadrao (pedidoDe student course "2026.2"))
            duplicada `shouldBe` Left (ErroDeMatricula JaMatriculado)
        it "respeita o limite de matrículas ativas por semestre" do
            student <- novoAluno "1000011"
            cursoA <- novoCurso "INT4"
            cursoB <- novoCurso "INT5"
            let limiteUm = configuracaoPadrao { matriculasPorSemestre = 1 }
            _ <- matricularOuFalhar limiteUm (pedidoDe student cursoA "2026.2")
            resultado <- executar (matricular limiteUm (pedidoDe student cursoB "2026.2"))
            resultado `shouldBe` Left (ErroDeMatricula (LimiteDoSemestre 1))

    describe "trocar matrícula mantém a antiga no histórico" do
        it "encerra a antiga com as notas e cria a nova ligada a ela" do
            student <- novoAluno "1000020"
            cursoA <- novoCurso "INT6"
            cursoB <- novoCurso "INT7"
            antiga <- matricularOuFalhar configuracaoPadrao (pedidoDe student cursoA "2026.2")
            _ <- createRecord (notaDe antiga 8)
            resultado <- executar (trocarMatricula configuracaoPadrao antiga.id (newRecord @Enrollment |> set #courseId cursoB.id |> set #semester "2027.1"))
            nova <- either (\erro -> expectationFailure (cs (mensagemDoErro erro)) >> error "inalcançável") pure resultado
            encerrada <- fetch antiga.id
            encerrada.status `shouldBe` Encerrada
            isJust encerrada.closedAt `shouldBe` True
            encerrada.replacedById `shouldBe` Just nova.id
            nova.status `shouldBe` Ativa
            nova.studentId `shouldBe` student.id
            notasDaAntiga <- query @Grade |> filterWhere (#enrollmentId, antiga.id) |> fetchCount
            notasDaAntiga `shouldBe` 1
        it "não troca uma matrícula já encerrada nem lança nota nela" do
            student <- novoAluno "1000021"
            cursoA <- novoCurso "INT8"
            cursoB <- novoCurso "INT9"
            antiga <- matricularOuFalhar configuracaoPadrao (pedidoDe student cursoA "2026.2")
            _ <- executar (trocarMatricula configuracaoPadrao antiga.id (newRecord @Enrollment |> set #courseId cursoB.id |> set #semester "2026.2"))
            outraTroca <- executar (trocarMatricula configuracaoPadrao antiga.id (newRecord @Enrollment |> set #courseId cursoA.id |> set #semester "2027.2"))
            outraTroca `shouldBe` Left (ErroDeMatricula MatriculaEncerrada)
            notaNaEncerrada <- executar (naMatriculaAtiva antiga.id (createRecord (notaDe antiga 7)))
            notaNaEncerrada `shouldBe` Left (ErroDeMatricula MatriculaEncerrada)
        it "troca recusada não deixa nada pela metade" do
            student <- novoAluno "1000022"
            course <- novoCurso "INT10"
            antiga <- matricularOuFalhar configuracaoPadrao (pedidoDe student course "2026.2")
            resultado <- executar (trocarMatricula configuracaoPadrao antiga.id (newRecord @Enrollment |> set #courseId course.id |> set #semester "2026.2"))
            resultado `shouldBe` Left (ErroDeMatricula JaMatriculado)
            depois <- fetch antiga.id
            depois.status `shouldBe` Ativa
            total <- query @Enrollment |> filterWhere (#studentId, student.id) |> fetchCount
            total `shouldBe` 1

    describe "concorrência" do
        it "trocas simultâneas da mesma matrícula: só uma é aceita" do
            student <- novoAluno "1000050"
            cursos <- mapM (\numero -> novoCurso ("CONC" <> tshow numero)) [1 .. 20 :: Int]
            antiga <- matricularOuFalhar configuracaoPadrao (pedidoDe student (headDe cursos) "2026.2")
            resultados <- forConcurrently (drop 1 cursos) \course ->
                executar (trocarMatricula configuracaoPadrao antiga.id (newRecord @Enrollment |> set #courseId course.id |> set #semester "2027.1"))
            length [() | Right _ <- resultados] `shouldBe` 1
            ativas <- query @Enrollment |> filterWhere (#studentId, student.id) |> filterWhere (#status, Ativa) |> fetchCount
            ativas `shouldBe` 1
        it "matrículas simultâneas do mesmo aluno respeitam o limite do semestre" do
            student <- novoAluno "1000051"
            cursos <- mapM (\numero -> novoCurso ("LIM" <> tshow numero)) [1 .. 10 :: Int]
            let limiteTres = configuracaoPadrao { matriculasPorSemestre = 3 }
            _ <- forConcurrently cursos \course -> executar (matricular limiteTres (pedidoDe student course "2026.2"))
            total <- query @Enrollment |> filterWhere (#studentId, student.id) |> fetchCount
            total `shouldBe` 3

    describe "transação" do
        it "um erro depois de gravar desfaz a gravação (rollback)" do
            resultado <- executar (emTransacao do
                _ <- noBanco (novoCurso "ROLLBACK")
                falhar FalhaDeCriptografia :: Operacao ())
            resultado `shouldBe` Left FalhaDeCriptografia
            sobrou <- query @Course |> filterWhere (#code, "ROLLBACK") |> fetchCount
            sobrou `shouldBe` 0

    describe "exclusão" do
        it "apagar o aluno apaga matrículas e notas (ON DELETE CASCADE)" do
            student <- novoAluno "1000030"
            course <- novoCurso "INT11"
            enrollment <- matricularOuFalhar configuracaoPadrao (pedidoDe student course "2026.2")
            _ <- createRecord (notaDe enrollment 9)
            deleteRecord student
            matriculas <- query @Enrollment |> filterWhere (#studentId, student.id) |> fetchCount
            notas <- query @Grade |> filterWhere (#enrollmentId, enrollment.id) |> fetchCount
            (matriculas, notas) `shouldBe` (0, 0)
        it "apagar a matrícula nova solta o vínculo da antiga (ON DELETE SET NULL)" do
            student <- novoAluno "1000031"
            cursoA <- novoCurso "INT12"
            cursoB <- novoCurso "INT13"
            antiga <- matricularOuFalhar configuracaoPadrao (pedidoDe student cursoA "2026.2")
            Right nova <- executar (trocarMatricula configuracaoPadrao antiga.id (newRecord @Enrollment |> set #courseId cursoB.id |> set #semester "2026.2"))
            deleteRecord nova
            depois <- fetch antiga.id
            depois.replacedById `shouldBe` Nothing
            depois.status `shouldBe` Encerrada

    describe "painel com dados do banco" do
        it "conta cada aluno uma vez e ignora matrícula encerrada" do
            student <- novoAluno "1000040"
            cursoA <- novoCurso "PAINEL1"
            cursoB <- novoCurso "PAINEL2"
            primeira <- matricularOuFalhar configuracaoPadrao (pedidoDe student cursoA "2026.2")
            segunda <- matricularOuFalhar configuracaoPadrao (pedidoDe student cursoB "2026.2")
            _ <- createRecord (notaDe primeira 10)
            _ <- createRecord (notaDe segunda 6)
            Right terceira <- executar (trocarMatricula configuracaoPadrao segunda.id (newRecord @Enrollment |> set #courseId cursoB.id |> set #semester "2027.1"))
            _ <- createRecord (notaDe terceira 8)
            matriculas <- carregarMatriculas
            alunos <- carregarAlunos
            let soDoAluno = filter (\aluno -> aluno.ra == "1000040") alunos
                painel = runReader (montarPainel [] soDoAluno semFiltros matriculas) configuracaoPadrao
            length painel.desempenhos `shouldBe` 1
            length painel.matriculasDoPainel `shouldBe` 2
            map (.mediaDoAluno) painel.desempenhos `shouldBe` [Just 9]
