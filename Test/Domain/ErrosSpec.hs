module Test.Domain.ErrosSpec where

import Test.Hspec
import IHP.Prelude
import qualified Data.Text as Text
import Application.Domain.Types
import Application.Domain.Erros
import Application.Domain.Exclusao (ErroExclusao (..))
import Application.Domain.PipelineMatricula (ErroMatricula (..))

-- | Trecho no formato em que o PostgreSQL relata a violação de uma restrição.
violacao :: Text -> Text
violacao restricao = "ServerError \"23505\" \"duplicate key value violates unique constraint \\\"" <> restricao <> "\\\"\""

tests :: Spec
tests = describe "Application.Domain.Erros" do
    describe "erroDoBanco" do
        it "reconhece a restrição pelo nome e traduz" do
            erroDoBanco (violacao "students_email_key") `shouldBe` RestricaoDoBanco "students_email_key"
            mensagemDoErro (erroDoBanco (violacao "students_email_key")) `shouldBe` "Este e-mail já está cadastrado"
        it "prefere o nome mais longo quando um contém outro" do
            erroDoBanco (violacao "enrollments_student_id_course_id_semester_key")
                `shouldBe` RestricaoDoBanco "enrollments_student_id_course_id_semester_key"
        it "erro sem restrição conhecida vira falha genérica, sem vazar o detalhe técnico" do
            let erro = erroDoBanco "connection refused"
            erro `shouldBe` FalhaNoBanco "connection refused"
            mensagemDoErro erro `shouldNotSatisfy` Text.isInfixOf "connection"

    describe "mensagemDaRestricao" do
        it "restrição desconhecida ainda gera uma mensagem" do
            mensagemDaRestricao "nova_restricao" `shouldBe` "O banco recusou o dado (nova_restricao)."

    describe "gravidadeDoErro" do
        it "só banco e criptografia são falhas internas" do
            gravidadeDoErro (FalhaNoBanco "x") `shouldBe` FalhaInterna
            gravidadeDoErro FalhaDeCriptografia `shouldBe` FalhaInterna
        it "o resto é erro do usuário e não vai para o log" do
            map gravidadeDoErro
                [ ErroDeValidacao (CampoVazio "nome")
                , ErroDeMatricula JaMatriculado
                , ErroDeExclusao HistoricoProtegido
                , NaoEncontrado "aluno"
                , RestricaoDoBanco "students_email_key"
                ]
                `shouldSatisfy` all (== ErroDoUsuario)

    describe "mensagemDoErro" do
        it "delega para a mensagem de cada camada" do
            mensagemDoErro (ErroDeValidacao (RaInvalido "12")) `shouldBe` "O RA deve ter 7 dígitos, por exemplo 2026001"
            mensagemDoErro (ErroDeExclusao ProprioUsuario) `shouldBe` "Você não pode excluir o próprio usuário."
            mensagemDoErro (NaoEncontrado "aluno") `shouldBe` "Não encontrado: aluno"

    describe "traduzirMensagemDoFormulario" do
        it "traduz as mensagens do IHP e mantém as outras" do
            traduzirMensagemDoFormulario "This field cannot be empty" `shouldBe` "Campo obrigatório"
            traduzirMensagemDoFormulario "Mensagem própria" `shouldBe` "Mensagem própria"
