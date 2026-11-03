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
        students <- query @Student |> fetch
        render IndexView { .. }

    action NewStudentAction = do
        let student = newRecord
        render NewView { .. }

    action ShowStudentAction { studentId } = do
        student <- fetch studentId
        matriculas <- matriculasDoAluno student.registrationNumber <$> carregarMatriculas
        let papel = currentUser.role_
            mostrarCpf = if podeVerDadosSensiveis papel then formatarCpf else mascararCpf
            cpfExibido = mostrarCpf <$> (student.cpf >>= decifrar chaveDaAplicacao)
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
                Right student -> do
                    student <- cifrarCpf student
                    student <- student |> updateRecord
                    setSuccessMessage "Aluno atualizado"
                    redirectTo ShowStudentAction { .. }

    action CreateStudentAction = do
        let student = newRecord @Student
        student
            |> buildStudent
            |> validateStudentIsUnique
            >>= ifValid \case
                Left student -> render NewView { .. }
                Right student -> do
                    student <- cifrarCpf student
                    student <- student |> createRecord
                    setSuccessMessage "Aluno cadastrado"
                    redirectTo StudentsAction

    action DeleteStudentAction { studentId } = do
        student <- fetch studentId
        deleteRecord student
        setSuccessMessage "Aluno excluído"
        redirectTo StudentsAction

buildStudent student = student
    |> fill @'["name", "email", "registrationNumber", "cpf"]
    |> modify #cpf textoOpcional
    |> validateField #name (validarCom (validarNaoVazio "nome"))
    |> validateField #email (validarCom validarEmail)
    |> validateField #registrationNumber (validarCom validarRa)
    |> validateField #cpf (validarCom (traverse validarCpf))

validateStudentIsUnique student = student
    |> validarUnico #email "Este e-mail já está cadastrado"
    >>= validarUnico #registrationNumber "Esta matrícula já está cadastrada"

chaveDaAplicacao :: (?context :: ControllerContext) => ChaveDeCriptografia
chaveDaAplicacao = getAppConfig @ChaveDeCriptografia

cifrarCpf :: (?context :: ControllerContext) => Student -> IO Student
cifrarCpf student = do
    let cpfLimpo = student.cpf >>= either (const Nothing) Just . validarCpf
    cpfCifrado <- traverse (cifrarCampo chaveDaAplicacao) cpfLimpo
    pure (student |> set #cpf cpfCifrado)
