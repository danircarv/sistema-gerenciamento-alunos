module Test.Domain.ErrosSpec where

import Test.Hspec
import IHP.Prelude
import Application.Domain.Types
import Application.Domain.Erros
import Application.Domain.PipelineMatricula (ErroMatricula (..))

erroUnico :: Text
erroUnico = "HasqlError (SessionUsageError (StatementSessionError ... \"23505\" \"duplicate key value violates unique constraint \\\"students_email_key\\\"\" ...))"

tests :: Spec
tests = describe "Application.Domain.Erros" do
    it "reconhece a restrição violada pelo nome no texto do erro do banco" do
        erroDoBanco erroUnico `shouldBe` RestricaoDoBanco "students_email_key"
        restricaoViolada "violates check constraint \"grades_value_range\"" `shouldBe` Just "grades_value_range"
    it "prefere o nome mais específico quando um contém outro" do
        restricaoViolada "violates check constraint \"students_registration_number_format\""
            `shouldBe` Just "students_registration_number_format"
    it "erro sem restrição conhecida vira falha genérica, sem expor detalhes" do
        erroDoBanco "connection refused" `shouldBe` FalhaNoBanco "connection refused"
        mensagemDoErro (FalhaNoBanco "connection refused") `shouldBe` "Não foi possível salvar agora. Tente de novo em instantes."
    it "cada erro vira uma mensagem em português" do
        mensagemDoErro (RestricaoDoBanco "students_email_key") `shouldBe` "Este e-mail já está cadastrado"
        mensagemDoErro (ErroDeValidacao (RaInvalido "12")) `shouldBe` "O RA deve ter 7 dígitos, por exemplo 2026001"
        mensagemDoErro (ErroDeMatricula MatriculaEncerrada)
            `shouldBe` "Esta matrícula está encerrada e fica só no histórico. Use a matrícula nova."
        mensagemDoErro FalhaDeCriptografia `shouldBe` "Não foi possível proteger o dado sensível. Nada foi salvo."
    it "restrição desconhecida ainda gera mensagem" do
        mensagemDaRestricao "outra_restricao" `shouldBe` "O banco recusou o dado (outra_restricao)."
    it "traduz as mensagens de formulário que o IHP escreve em inglês" do
        traduzirMensagemDoFormulario "This field cannot be empty" `shouldBe` "Campo obrigatório"
        traduzirMensagemDoFormulario "has to be a number with decimals" `shouldBe` "Informe um número válido"
        traduzirMensagemDoFormulario "Mensagem própria" `shouldBe` "Mensagem própria"
