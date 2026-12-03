module Test.Domain.PipelineMatriculaSpec where

import Test.Hspec
import IHP.Prelude
import Generated.Enums (EnrollmentStatus (..))
import Application.Domain.Types
import Application.Domain.PipelineMatricula

pedido :: Text -> Text -> PedidoMatricula Text
pedido curso semestre = PedidoMatricula { cursoPedido = curso, semestrePedido = semestre }

ativas :: [PedidoMatricula Text]
ativas = [pedido "PF101" "2026.2", pedido "BD201" "2026.2"]

encerrada :: PedidoMatricula Text
encerrada = pedido "ES110" "2026.2"

todas :: [PedidoMatricula Text]
todas = encerrada : ativas

processar :: Int -> PedidoMatricula Text -> Either ErroMatricula (PedidoMatricula Text)
processar limite novo = processarMatricula limite ativas todas novo Left Right

tests :: Spec
tests = describe "Application.Domain.PipelineMatricula (CPS)" do
    it "pedido válido chega à continuação de sucesso, já normalizado" do
        processar 6 (pedido "MA100" " 2026.2 ") `shouldBe` Right (pedido "MA100" "2026.2")
    it "para na primeira etapa que falha" do
        processar 6 (pedido "MA100" "2026/2") `shouldBe` Left (FormatoInvalido (SemestreInvalido "2026/2"))
        processar 6 (pedido "PF101" "2026.2") `shouldBe` Left JaMatriculado
        processar 2 (pedido "MA100" "2026.2") `shouldBe` Left (LimiteDoSemestre 2)
    it "matrícula encerrada conta como duplicada, porque o banco não aceita repetir" do
        processar 6 encerrada `shouldBe` Left JaMatriculado
    it "matrícula encerrada não ocupa vaga no limite do semestre" do
        processar 3 (pedido "MA100" "2026.2") `shouldBe` Right (pedido "MA100" "2026.2")
    it "o limite só conta matrículas do mesmo semestre" do
        processar 2 (pedido "MA100" "2027.1") `shouldBe` Right (pedido "MA100" "2027.1")
    it "quem chama escolhe o tipo do resultado pelas continuações" do
        processarMatricula 6 ativas todas (pedido "PF101" "2026.2") mensagemErroMatricula (const "ok")
            `shouldBe` "Este aluno já tem matrícula neste curso neste semestre"
        verificarDuplicidade todas (pedido "MA100" "2026.2") (const False) (const True) `shouldBe` True
    it "só matrícula ativa aceita troca e notas" do
        exigirAtiva Ativa `shouldBe` Right ()
        exigirAtiva Encerrada `shouldBe` Left MatriculaEncerrada
