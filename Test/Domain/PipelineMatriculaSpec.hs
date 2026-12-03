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

-- | Inclui uma matrícula encerrada: ela bloqueia repetição, mas não ocupa vaga.
todas :: [PedidoMatricula Text]
todas = pedido "ES110" "2026.1" : ativas

processar :: Int -> PedidoMatricula Text -> Either ErroMatricula (PedidoMatricula Text)
processar limite novo = processarMatricula limite ativas todas novo Left Right

tests :: Spec
tests = describe "Application.Domain.PipelineMatricula (CPS)" do
    it "pedido válido chega à continuação de sucesso, já normalizado" do
        processar 6 (pedido "ES110" " 2026.2 ") `shouldBe` Right (pedido "ES110" "2026.2")
    it "para na primeira etapa que falha" do
        processar 6 (pedido "ES110" "2026/2") `shouldBe` Left (FormatoInvalido (SemestreInvalido "2026/2"))
        processar 6 (pedido "PF101" "2026.2") `shouldBe` Left JaMatriculado
        processar 2 (pedido "ES110" "2026.2") `shouldBe` Left (LimiteDoSemestre 2)
    it "o formato é checado antes da duplicidade" do
        processar 0 (pedido "PF101" "2026-2") `shouldBe` Left (FormatoInvalido (SemestreInvalido "2026-2"))
    it "matrícula encerrada impede repetir curso e semestre" do
        processar 6 (pedido "ES110" "2026.1") `shouldBe` Left JaMatriculado
    it "o limite só conta matrículas ativas do mesmo semestre" do
        processar 2 (pedido "ES110" "2027.1") `shouldBe` Right (pedido "ES110" "2027.1")
        processar 1 (pedido "BD201" "2026.1") `shouldBe` Right (pedido "BD201" "2026.1")
    it "quem chama escolhe o tipo do resultado pelas continuações" do
        processarMatricula 6 ativas todas (pedido "PF101" "2026.2") mensagemErroMatricula (const "ok")
            `shouldBe` "Este aluno já tem matrícula neste curso neste semestre"
        verificarDuplicidade ativas (pedido "ES110" "2026.2") (const False) (const True) `shouldBe` True
    it "exigirAtiva recusa matrícula encerrada" do
        exigirAtiva Ativa `shouldBe` Right ()
        exigirAtiva Encerrada `shouldBe` Left MatriculaEncerrada
