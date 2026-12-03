module Test.Domain.ExclusaoSpec where

import Test.Hspec
import IHP.Prelude
import qualified Data.Text as Text
import Generated.Enums (EnrollmentStatus (..), UserRole (..))
import Application.Domain.Exclusao

comMatriculas, comNotas :: Int -> Vinculos
comMatriculas quantidade = semVinculos { matriculasVinculadas = quantidade }
comNotas quantidade = semVinculos { notasVinculadas = quantidade }

tests :: Spec
tests = describe "Application.Domain.Exclusao" do
    describe "aluno e curso" do
        it "sem matrículas pode excluir" do
            verificarExclusaoDeAluno semVinculos `shouldBe` Right ()
            verificarExclusaoDeCurso semVinculos `shouldBe` Right ()
        it "com matrículas recusa e informa quantas" do
            verificarExclusaoDeAluno (comMatriculas 2) `shouldBe` Left (PossuiMatriculas "o aluno" 2)
            verificarExclusaoDeCurso (comMatriculas 1) `shouldBe` Left (PossuiMatriculas "o curso" 1)
        it "notas sem matrícula não impedem (não acontece, mas a regra olha só matrículas)" do
            verificarExclusaoDeCurso (comNotas 3) `shouldBe` Right ()

    describe "matrícula" do
        it "ativa e sem notas pode excluir" do
            verificarExclusaoDeMatricula Ativa semVinculos `shouldBe` Right ()
        it "ativa com notas recusa" do
            verificarExclusaoDeMatricula Ativa (comNotas 2) `shouldBe` Left (PossuiNotas 2)
        it "encerrada é histórico, mesmo sem notas" do
            verificarExclusaoDeMatricula Encerrada semVinculos `shouldBe` Left HistoricoProtegido
            verificarExclusaoDeMatricula Encerrada (comNotas 5) `shouldBe` Left HistoricoProtegido

    describe "usuário" do
        it "ninguém exclui a si mesmo, nem com outros administradores" do
            verificarExclusaoDeUsuario True Admin 3 `shouldBe` Left ProprioUsuario
            verificarExclusaoDeUsuario True Professor 3 `shouldBe` Left ProprioUsuario
        it "o último administrador não pode sair" do
            verificarExclusaoDeUsuario False Admin 1 `shouldBe` Left UltimoAdministrador
        it "com outro administrador, pode" do
            verificarExclusaoDeUsuario False Admin 2 `shouldBe` Right ()
        it "professor pode ser excluído mesmo com um só administrador" do
            verificarExclusaoDeUsuario False Professor 1 `shouldBe` Right ()

    describe "mensagens" do
        it "concorda singular e plural" do
            mensagemErroExclusao (PossuiMatriculas "o curso" 1) `shouldSatisfy` Text.isInfixOf "o curso, que tem 1 matrícula."
            mensagemErroExclusao (PossuiMatriculas "o aluno" 3) `shouldSatisfy` Text.isInfixOf "que tem 3 matrículas."
            mensagemErroExclusao (PossuiNotas 1) `shouldSatisfy` Text.isInfixOf "1 nota lançada."
            mensagemErroExclusao (PossuiNotas 4) `shouldSatisfy` Text.isInfixOf "4 notas lançadas"
        it "toda variante tem mensagem" do
            map mensagemErroExclusao [PossuiMatriculas "x" 1, PossuiNotas 1, HistoricoProtegido, ProprioUsuario, UltimoAdministrador]
                `shouldSatisfy` (not . any Text.null)
