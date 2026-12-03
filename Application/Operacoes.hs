{-# LANGUAGE PackageImports #-}
-- | Operações da aplicação que tocam o banco. Todas devolvem 'Operacao':
-- regras de domínio entram com 'exigir', acessos ao banco com 'noBanco' e
-- o que precisa ser atômico com 'emTransacao'.
module Application.Operacoes
    ( module Application.Domain.Operacao
    , noBanco
    , emTransacao
    , cifrarCampo
    , salvar
    , matricular
    , trocarMatricula
    , naMatriculaAtiva
    , excluirAluno
    , excluirCurso
    , excluirMatricula
    , excluirUsuario
    ) where

import IHP.ControllerPrelude
import IHP.ModelSupport.Types (HasqlError, HasqlSessionError, RecordNotFoundException)
import qualified Control.Exception as Exception
import Control.Monad.Trans.Except (ExceptT (..), runExceptT)
import "crypton" Crypto.Random (getRandomBytes)
import Generated.Types
import Application.Domain.Types
import Application.Domain.Configuracao (Configuracao (..))
import Application.Domain.Criptografia
import Application.Domain.Erros
import Application.Domain.Exclusao
import Application.Domain.Operacao
import Application.Domain.PipelineMatricula

-- | Executa um acesso ao banco transformando as exceções do banco em 'Left'.
-- Só essas exceções são capturadas: as que o IHP usa para responder a requisição passam direto.
noBanco :: IO a -> Operacao a
noBanco = protegerCom
    [ Conversor \(erro :: HasqlError) -> erroDoBanco (tshow erro)
    , Conversor \(erro :: HasqlSessionError) -> erroDoBanco (tshow erro)
    , Conversor \(_ :: RecordNotFoundException) -> NaoEncontrado "registro"
    ]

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

-- | Grava um registro (com 'createRecord' ou 'updateRecord') sem deixar a
-- violação de uma restrição do banco virar página de erro.
salvar :: (registro -> IO salvo) -> registro -> Operacao salvo
salvar persistir registro = noBanco (persistir registro)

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

matricular :: (?modelContext :: ModelContext) => Configuracao -> Enrollment -> Operacao Enrollment
matricular configuracao enrollment = do
    validada <- validarPedido configuracao Nothing enrollment
    noBanco (createRecord validada)

-- | Em vez de alterar a matrícula, encerra a antiga (que fica no histórico com
-- as notas) e cria uma nova ligada a ela. Tudo ou nada: roda numa transação.
trocarMatricula :: (?modelContext :: ModelContext) => Configuracao -> Id Enrollment -> Enrollment -> Operacao Enrollment
trocarMatricula configuracao antigaId nova = emTransacao do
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
naMatriculaAtiva :: (?modelContext :: ModelContext) => Id Enrollment -> IO a -> Operacao a
naMatriculaAtiva matriculaId acao = do
    matricula <- noBanco (fetch matriculaId)
    exigir ErroDeMatricula (exigirAtiva matricula.status)
    noBanco acao

-- As exclusões contam os vínculos e apagam dentro da mesma transação, para que
-- uma matrícula criada entre a contagem e o DELETE não seja apagada em cascata.

excluirAluno :: (?modelContext :: ModelContext) => Id Student -> Operacao ()
excluirAluno alunoId = emTransacao do
    aluno <- noBanco (fetch alunoId)
    matriculas <- noBanco (query @Enrollment |> filterWhere (#studentId, alunoId) |> fetch)
    exigir ErroDeExclusao (verificarExclusaoDeAluno semVinculos { matriculasVinculadas = length matriculas })
    noBanco (deleteRecord aluno)

excluirCurso :: (?modelContext :: ModelContext) => Id Course -> Operacao ()
excluirCurso cursoId = emTransacao do
    curso <- noBanco (fetch cursoId)
    matriculas <- noBanco (query @Enrollment |> filterWhere (#courseId, cursoId) |> fetch)
    exigir ErroDeExclusao (verificarExclusaoDeCurso semVinculos { matriculasVinculadas = length matriculas })
    noBanco (deleteRecord curso)

excluirMatricula :: (?modelContext :: ModelContext) => Id Enrollment -> Operacao ()
excluirMatricula matriculaId = emTransacao do
    matricula <- noBanco (fetch matriculaId)
    notas <- noBanco (query @Grade |> filterWhere (#enrollmentId, matriculaId) |> fetch)
    exigir ErroDeExclusao (verificarExclusaoDeMatricula matricula.status semVinculos { notasVinculadas = length notas })
    noBanco (deleteRecord matricula)

-- | Recebe o id de quem está logado para impedir a autoexclusão.
excluirUsuario :: (?modelContext :: ModelContext) => Id User -> Id User -> Operacao ()
excluirUsuario logadoId usuarioId = emTransacao do
    usuario <- noBanco (fetch usuarioId)
    usuarios <- noBanco (query @User |> fetch)
    let administradores = length (filter (\outro -> outro.role_ == Admin) usuarios)
    exigir ErroDeExclusao (verificarExclusaoDeUsuario (usuarioId == logadoId) usuario.role_ administradores)
    noBanco (deleteRecord usuario)
