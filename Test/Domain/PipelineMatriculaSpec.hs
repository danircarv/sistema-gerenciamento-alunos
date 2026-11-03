module Test.Domain.PipelineMatriculaSpec where

import Test.Hspec
import IHP.Prelude
import Application.Domain.Types
import Application.Domain.PipelineMatricula

pedido :: Text -> Text -> PedidoMatricula Text
pedido curso semestre = PedidoMatricula { cursoPedido = curso, semestrePedido = semestre }

existentes :: [PedidoMatricula Text]
existentes = [pedido "PF101" "2026.2", pedido "BD201" "2026.2"]

processar :: Int -> PedidoMatricula Text -> Either ErroMatricula (PedidoMatricula Text)
processar limite novo = processarMatricula limite existentes novo Left Right

tests :: Spec
tests = describe "Application.Domain.PipelineMatricula (CPS)" do
    it "pedido válido chega à continuação de sucesso, já normalizado" do
        processar 6 (pedido "ES110" " 2026.2 ") `shouldBe` Right (pedido "ES110" "2026.2")
    it "para na primeira etapa que falha" do
        processar 6 (pedido "ES110" "2026/2") `shouldBe` Left (FormatoInvalido (SemestreInvalido "2026/2"))
        processar 6 (pedido "PF101" "2026.2") `shouldBe` Left JaMatriculado
        processar 2 (pedido "ES110" "2026.2") `shouldBe` Left (LimiteDoSemestre 2)
    it "o limite só conta matrículas do mesmo semestre" do
        processar 2 (pedido "ES110" "2027.1") `shouldBe` Right (pedido "ES110" "2027.1")
    it "quem chama escolhe o tipo do resultado pelas continuações" do
        processarMatricula 6 existentes (pedido "PF101" "2026.2") mensagemErroMatricula (const "ok")
            `shouldBe` "Este aluno já está matriculado neste curso neste semestre"
        verificarDuplicidade existentes (pedido "ES110" "2026.2") (const False) (const True) `shouldBe` True
