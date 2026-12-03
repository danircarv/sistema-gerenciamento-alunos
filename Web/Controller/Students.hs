module Web.Controller.Students where

import Web.Controller.Prelude
import Data.Traversable (traverse)
import Web.View.Students.Index
import Web.View.Students.New
import Web.View.Students.Edit
import Web.View.Students.Show

instance Controller StudentsController where
    beforeAction = exigirAcesso Alunos case ?theAction of
        StudentsAction -> Ler
        ShowStudentAction {} -> Ler
        -- Exportar entrega o CPF aberto, então fica com quem pode escrever: o administrador.
        _ -> Escrever

    action StudentsAction = do
        pagina <- paginaPedida <$> (query @Student |> fetchCount)
        students <- query @Student
            |> orderBy #name
            |> naPagina pagina
            |> fetch
        render IndexView { .. }

    action NewStudentAction = do
        let student = newRecord
        render NewView { .. }

    action ShowStudentAction { studentId } = do
        student <- fetch studentId
        matriculas <- carregarMatriculasDoAluno student.id
        let papel = currentUser.role_
            mostrarCpf = if podeVerCpfCompleto papel then formatarCpf else mascararCpf
            cpfExibido = case student.cpf of
                Nothing -> "não informado"
                Just cifrado -> maybe "ilegível (a chave de criptografia mudou)" mostrarCpf (decifrar chaveDaAplicacao cifrado)
            cpfNoBanco = if podeVerCpfCompleto papel then student.cpf else Nothing
            podeGerenciar = podeAcessar papel Alunos Escrever
        when (podeVerCpfCompleto papel && isJust student.cpf) do
            registrarEvento currentUserId VerCpf (Just student.id)
        render ShowView { .. }

    action EditStudentAction { studentId } = do
        student <- fetch studentId
        recusarSeAnonimizado student
        let studentComCpfAberto = student |> set #cpf (formatarCpf <$> (student.cpf >>= decifrar chaveDaAplicacao))
        when (isJust student.cpf) do
            registrarEvento currentUserId VerCpf (Just student.id)
        render EditView { student = studentComCpfAberto }

    action UpdateStudentAction { studentId } = do
        student <- fetch studentId
        recusarSeAnonimizado student
        student
            |> buildStudent
            |> validateStudentIsUnique
            >>= ifValid \case
                Left student -> render EditView { .. }
                Right student -> comResultado (salvarAluno currentUserId EditarAluno updateRecord student)
                    (\erro -> do
                        setErrorMessage (mensagemDoErro erro)
                        render EditView { .. })
                    (\student -> do
                        setSuccessMessage "Aluno atualizado"
                        redirectTo ShowStudentAction { studentId = student.id })

    action CreateStudentAction = do
        newRecord @Student
            |> buildStudent
            |> validateStudentIsUnique
            >>= ifValid \case
                Left student -> render NewView { .. }
                Right student -> comResultado (salvarAluno currentUserId CadastrarAluno createRecord student)
                    (\erro -> do
                        setErrorMessage (mensagemDoErro erro)
                        render NewView { .. })
                    (\_ -> do
                        setSuccessMessage "Aluno cadastrado"
                        redirectTo StudentsAction)

    action DeleteStudentAction { studentId } = do
        student <- fetch studentId
        deleteRecord student
        registrarEvento currentUserId ExcluirAluno (Just studentId)
        setSuccessMessage "Aluno excluído"
        redirectTo StudentsAction

    -- | A cópia dos dados que o aluno pode pedir (LGPD, art. 18, II e V), em JSON.
    action ExportStudentAction { studentId } = do
        student <- fetch studentId
        recusarSeAnonimizado student
        matriculas <- carregarMatriculasDoAluno student.id
        agora <- getCurrentTime
        let dados = DadosDoTitular
                { titular = alunoDeStudent student
                , cpfDoTitular = formatarCpf <$> (student.cpf >>= decifrar chaveDaAplicacao)
                , cadastradoEm = student.createdAt
                , geradoEm = agora
                }
        registrarEvento currentUserId ExportarDados (Just student.id)
        setHeader ("Content-Disposition", "attachment; filename=\"dados-aluno-" <> cs student.registrationNumber <> ".json\"")
        renderJson (exportarDados dados matriculas)

    -- | Atende o pedido de eliminação (LGPD, art. 18, IV e VI) sem apagar o
    -- histórico escolar, que a escola é obrigada a guardar.
    action AnonymizeStudentAction { studentId } =
        comResultado (anonimizarAluno currentUserId studentId)
            (\erro -> do
                setErrorMessage (mensagemDoErro erro)
                redirectTo ShowStudentAction { studentId })
            (\_ -> do
                setSuccessMessage "Dados pessoais do aluno anonimizados. Matrículas e notas continuam no histórico."
                redirectTo ShowStudentAction { studentId })

recusarSeAnonimizado :: (?context :: ControllerContext, ?request :: Request, ?respond :: Respond) => Student -> IO ()
recusarSeAnonimizado student = when (isJust student.anonymizedAt) do
    setErrorMessage "Os dados pessoais deste aluno foram anonimizados. Não há mais o que editar nem exportar."
    earlyReturn (redirectTo ShowStudentAction { studentId = student.id })

buildStudent :: (?request :: Request) => Student -> Student
buildStudent student = student
    |> fill @'["name", "email", "registrationNumber", "cpf"]
    |> traduzirFalhas
    |> modify #cpf textoOpcional
    |> validateField #name (validarCom (validarNaoVazio "nome"))
    |> validateField #email (validarCom validarEmail)
    |> validateField #registrationNumber (validarCom validarRa)
    |> validateField #cpf (validarCom (traverse validarCpf))

validateStudentIsUnique :: (?context :: ControllerContext, ?modelContext :: ModelContext) => Student -> IO Student
validateStudentIsUnique student = student
    |> set #cpfHash (indiceDoCpf chaveDaAplicacao student.cpf)
    |> validarUnico #email "Este e-mail já está cadastrado"
    >>= validarUnico #registrationNumber "Este RA já está cadastrado"
    >>= validarCpfUnico

-- | O CPF fica cifrado com nonce aleatório, então a comparação é pelo índice.
-- O erro vai para o campo #cpf, que é o que aparece no formulário.
validarCpfUnico :: (?modelContext :: ModelContext) => Student -> IO Student
validarCpfUnico student = case student.cpfHash of
    Nothing -> pure student
    Just indice -> do
        repetido <- query @Student
            |> filterWhere (#cpfHash, Just indice)
            |> filterWhereNot (#id, student.id)
            |> fetchExists
        pure if repetido then student |> attachFailure #cpf "Este CPF já está cadastrado" else student

-- | Cifra o CPF, grava e registra na auditoria, tudo numa transação. Se a cifra
-- ou o banco falharem, nada é gravado e o erro volta em 'Left'.
-- Dois cadastros simultâneos com o mesmo CPF passam pela checagem acima, mas o
-- UNIQUE de cpf_hash recusa o segundo e o erro volta como "Este CPF já está cadastrado".
salvarAluno :: (?context :: ControllerContext, ?modelContext :: ModelContext) => Id User -> AuditAction -> (Student -> IO Student) -> Student -> Operacao Student
salvarAluno usuario acao persistir student = emTransacao do
    cpfCifrado <- traverse (cifrarCampo chaveDaAplicacao) (cpfNormalizado student.cpf)
    salvo <- noBanco (persistir (student |> set #cpf cpfCifrado))
    noBanco (registrarEvento usuario acao (Just salvo.id))
    pure salvo
