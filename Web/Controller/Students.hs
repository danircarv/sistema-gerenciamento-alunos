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
            mostrarCpf = if podeVerDadosSensiveis papel then formatarCpf else mascararCpf
            cpfExibido = case student.cpf of
                Nothing -> "não informado"
                Just cifrado -> maybe "ilegível (a chave de criptografia mudou)" mostrarCpf (decifrar chaveDaAplicacao cifrado)
            cpfNoBanco = if podeVerDadosSensiveis papel then student.cpf else Nothing
        render ShowView { .. }

    action EditStudentAction { studentId } = do
        student <- fetch studentId
        let studentComCpfAberto = student |> set #cpf (formatarCpf <$> (student.cpf >>= decifrar chaveDaAplicacao))
        render EditView { student = studentComCpfAberto }

    action UpdateStudentAction { studentId } = do
        student <- fetch studentId
        student
            |> buildStudent
            |> validateStudentIsUnique
            >>= ifValid \case
                Left student -> render EditView { .. }
                Right student -> comResultado (salvarAluno updateRecord student)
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
                Right student -> comResultado (salvarAluno createRecord student)
                    (\erro -> do
                        setErrorMessage (mensagemDoErro erro)
                        render NewView { .. })
                    (\_ -> do
                        setSuccessMessage "Aluno cadastrado"
                        redirectTo StudentsAction)

    action DeleteStudentAction { studentId } = do
        student <- fetch studentId
        deleteRecord student
        setSuccessMessage "Aluno excluído"
        redirectTo StudentsAction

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

-- | Cifra o CPF e grava. Se a cifra ou o banco falharem, nada é gravado e o erro volta em 'Left'.
-- Dois cadastros simultâneos com o mesmo CPF passam pela checagem acima, mas o
-- UNIQUE de cpf_hash recusa o segundo e o erro volta como "Este CPF já está cadastrado".
salvarAluno :: (?context :: ControllerContext, ?modelContext :: ModelContext) => (Student -> IO Student) -> Student -> Operacao Student
salvarAluno persistir student = do
    cpfCifrado <- traverse (cifrarCampo chaveDaAplicacao) (cpfNormalizado student.cpf)
    noBanco (persistir (student |> set #cpf cpfCifrado))
