{-# LANGUAGE PackageImports #-}
module Application.Operacoes
    ( Operacao
    , executar
    , comResultado
    , falhar
    , exigir
    , noBanco
    , emTransacao
    , cifrarCampo
    , cpfNormalizado
    , indiceDoCpf
    , indexarCpfsAntigos
    , registrarEvento
    , anonimizarAluno
    , matricular
    , trocarMatricula
    , naMatriculaAtiva
    ) where

import IHP.ControllerPrelude
import IHP.ModelSupport.Types (HasqlError, HasqlSessionError, RecordNotFoundException)
import qualified Control.Exception as Exception
import Control.Monad (void)
import Control.Monad.Trans.Except (ExceptT (..), except, runExceptT, throwE)
import qualified Data.Bifunctor as Bifunctor
import "crypton" Crypto.Random (getRandomBytes)
import Generated.Types
import Application.Domain.Types
import Application.Domain.Configuracao (Configuracao (..))
import Application.Domain.Cpf (validarCpf)
import Application.Domain.Criptografia
import Application.Domain.Erros
import Application.Domain.Lgpd (DadosAnonimos (..), dadosAnonimos)
import Application.Domain.PipelineMatricula
import qualified Data.UUID as UUID

-- | Uma operação que faz IO e pode falhar com um 'ErroAplicacao' em vez de
-- lançar exceção. Os passos se encadeiam com @do@ e o primeiro erro interrompe o resto.
type Operacao = ExceptT ErroAplicacao IO

executar :: Operacao a -> IO (Either ErroAplicacao a)
executar = runExceptT

-- | Roda a operação e entrega o resultado a uma das duas continuações.
comResultado :: Operacao a -> (ErroAplicacao -> IO r) -> (a -> IO r) -> IO r
comResultado operacao seErro seOk = runExceptT operacao >>= either seErro seOk

falhar :: ErroAplicacao -> Operacao a
falhar = throwE

exigir :: (erro -> ErroAplicacao) -> Either erro a -> Operacao a
exigir converter = except . Bifunctor.first converter

-- | Executa um acesso ao banco transformando as exceções do banco em 'Left'.
-- Só essas exceções são capturadas: as que o IHP usa para responder a requisição passam direto.
noBanco :: IO a -> Operacao a
noBanco acao = ExceptT ((Right <$> acao) `Exception.catches`
    [ Exception.Handler \(erro :: HasqlError) -> pure (Left (erroDoBanco (tshow erro)))
    , Exception.Handler \(erro :: HasqlSessionError) -> pure (Left (erroDoBanco (tshow erro)))
    , Exception.Handler \(_ :: RecordNotFoundException) -> pure (Left (NaoEncontrado "registro"))
    ])

newtype Desfazer = Desfazer ErroAplicacao deriving (Show)

instance Exception Desfazer

-- | Roda a operação numa transação. Se ela terminar em 'Left', a exceção
-- 'Desfazer' faz o IHP dar rollback e o erro volta como 'Left'.
emTransacao :: (?modelContext :: ModelContext) => ((?modelContext :: ModelContext) => Operacao a) -> Operacao a
emTransacao operacao = ExceptT $
    Exception.handle (\(Desfazer erro) -> pure (Left erro))
        (withTransaction (runExceptT operacao >>= either (Exception.throwIO . Desfazer) (pure . Right)))

cifrarCampo :: ChaveDeCriptografia -> Text -> Operacao Text
cifrarCampo chave texto = do
    nonce <- lift (getRandomBytes tamanhoDoNonce)
    maybe (falhar FalhaDeCriptografia) pure (cifrarComNonce chave nonce texto)

-- | Só os 11 dígitos de um CPF válido. 'Nothing' sem CPF ou com CPF inválido.
cpfNormalizado :: Maybe Text -> Maybe Text
cpfNormalizado cpf = cpf >>= either (const Nothing) Just . validarCpf

-- | O índice usa o CPF sem pontuação: "529.982.247-25" e "52998224725" são o mesmo aluno.
indiceDoCpf :: ChaveDeCriptografia -> Maybe Text -> Maybe Text
indiceDoCpf chave cpf = indiceCego chave <$> cpfNormalizado cpf

-- | Dá índice aos CPFs gravados antes de a coluna cpf_hash existir. Roda na
-- subida do servidor e não faz nada quando todos já têm índice. Se dois alunos
-- antigos têm o mesmo CPF, o cadastrado primeiro fica com o índice e os outros
-- voltam na lista, para alguém corrigir o cadastro.
indexarCpfsAntigos :: (?modelContext :: ModelContext) => ChaveDeCriptografia -> IO [Student]
indexarCpfsAntigos chave = do
    pendentes <- query @Student
        |> filterWhereNot (#cpf, Nothing)
        |> filterWhere (#cpfHash, Nothing)
        |> orderBy #createdAt
        |> fetch
    catMaybes <$> forM pendentes \student ->
        case indiceDoCpf chave (student.cpf >>= decifrar chave) of
            Nothing -> pure Nothing
            Just indice -> do
                gravou <- executar (noBanco (student |> set #cpfHash (Just indice) |> updateRecord))
                pure (either (const (Just student)) (const Nothing) gravou)

-- | Grava quem fez o quê com os dados de qual aluno. Só guarda ids, para a
-- auditoria não virar mais uma cópia dos dados pessoais. Os ids não são chave
-- estrangeira de propósito: o registro precisa sobreviver à exclusão do aluno
-- ou do usuário.
registrarEvento :: (?modelContext :: ModelContext) => Id User -> AuditAction -> Maybe (Id Student) -> IO ()
registrarEvento usuario acao aluno = newRecord @AuditEvent
    |> set #userId (unpackId usuario)
    |> set #studentId (unpackId <$> aluno)
    |> set #action acao
    |> createRecord
    |> void

-- | Troca nome, e-mail e RA por valores sem relação com a pessoa e apaga o CPF.
-- Matrículas e notas ficam: a escola é obrigada a guardar o histórico escolar,
-- e os indicadores do painel continuam certos. A troca e o registro na
-- auditoria acontecem na mesma transação.
anonimizarAluno :: (?modelContext :: ModelContext) => Id User -> Id Student -> Operacao Student
anonimizarAluno usuario alunoId = emTransacao do
    aluno <- noBanco (fetch alunoId)
    agora <- lift getCurrentTime
    let DadosAnonimos { nomeAnonimo, emailAnonimo, raAnonimo } = dadosAnonimos (UUID.toText (unpackId alunoId))
    anonimo <- noBanco (aluno
        |> set #name nomeAnonimo
        |> set #email emailAnonimo
        |> set #registrationNumber raAnonimo
        |> set #cpf Nothing
        |> set #cpfHash Nothing
        |> set #anonymizedAt (Just agora)
        |> updateRecord)
    noBanco (registrarEvento usuario AnonimizarAluno (Just alunoId))
    pure anonimo

pedidoDe :: Enrollment -> PedidoMatricula (Id Course)
pedidoDe enrollment = PedidoMatricula { cursoPedido = enrollment.courseId, semestrePedido = enrollment.semester }

-- | Passa o pedido pelo pipeline em CPS. A matrícula que está sendo substituída
-- não conta para o limite, porque será encerrada na mesma transação.
validarPedido :: (?modelContext :: ModelContext) => Configuracao -> Maybe (Id Enrollment) -> Enrollment -> Operacao Enrollment
validarPedido configuracao substituida enrollment = do
    doAluno <- noBanco (query @Enrollment |> filterWhere (#studentId, enrollment.studentId) |> fetch)
    let ativas = [pedidoDe outra | outra <- doAluno, outra.status == Ativa, Just outra.id /= substituida]
        todas = map pedidoDe doAluno
    pedido <- exigir ErroDeMatricula
        (processarMatricula configuracao.matriculasPorSemestre ativas todas (pedidoDe enrollment) Left Right)
    pure (enrollment |> set #semester pedido.semestrePedido)

-- | Faz as operações de matrícula de um mesmo aluno rodarem uma de cada vez.
-- O UPDATE trava a linha do aluno até o fim da transação: quem chega depois
-- espera e, quando continua, já lê o que a anterior gravou. O teste de estresse
-- mostrou o problema: 50 trocas simultâneas da mesma matrícula geravam 18 matrículas.
-- A trava usa o ORM porque o SQL cru do IHP não passa pela conexão da transação.
travarAluno :: (?modelContext :: ModelContext) => Id Student -> Operacao ()
travarAluno alunoId = do
    aluno <- noBanco (fetch alunoId)
    _ <- noBanco (aluno |> set #name aluno.name |> updateRecord)
    pure ()

matricular :: (?modelContext :: ModelContext) => Configuracao -> Enrollment -> Operacao Enrollment
matricular configuracao enrollment = emTransacao do
    travarAluno enrollment.studentId
    validada <- validarPedido configuracao Nothing enrollment
    noBanco (createRecord validada)

-- | Em vez de alterar a matrícula, encerra a antiga (que fica no histórico com
-- as notas) e cria uma nova ligada a ela. Tudo ou nada: roda numa transação.
trocarMatricula :: (?modelContext :: ModelContext) => Configuracao -> Id Enrollment -> Enrollment -> Operacao Enrollment
trocarMatricula configuracao antigaId nova = emTransacao do
    alunoDaMatricula <- (.studentId) <$> noBanco (fetch antigaId)
    travarAluno alunoDaMatricula
    antiga <- noBanco (fetch antigaId)
    exigir ErroDeMatricula (exigirAtiva antiga.status)
    validada <- validarPedido configuracao (Just antiga.id) (nova |> set #studentId antiga.studentId)
    criada <- noBanco (createRecord validada)
    agora <- lift getCurrentTime
    _ <- noBanco (antiga
        |> set #status Encerrada
        |> set #closedAt (Just agora)
        |> set #replacedById (Just criada.id)
        |> updateRecord)
    pure criada

-- | Só mexe em notas de matrícula ativa: as encerradas são histórico.
naMatriculaAtiva :: (?modelContext :: ModelContext) => Id Enrollment -> ((?modelContext :: ModelContext) => IO a) -> Operacao a
naMatriculaAtiva matriculaId acao = emTransacao do
    alunoDaMatricula <- (.studentId) <$> noBanco (fetch matriculaId)
    travarAluno alunoDaMatricula
    matricula <- noBanco (fetch matriculaId)
    exigir ErroDeMatricula (exigirAtiva matricula.status)
    noBanco acao
