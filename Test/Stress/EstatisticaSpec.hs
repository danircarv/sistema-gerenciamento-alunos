module Test.Stress.EstatisticaSpec where

import Test.Hspec
import IHP.Prelude
import qualified Data.Map.Strict as Map
import Stress.Estatistica

ok, erro500, semConexao :: Double -> Medicao
ok latencia = Medicao latencia (RespostaHttp 200)
erro500 latencia = Medicao latencia (RespostaHttp 500)
semConexao latencia = Medicao latencia (FalhaDeConexao "recusada")

tests :: Spec
tests = describe "Stress.Estatistica" do
    describe "percentil (posto mais próximo)" do
        it "lista vazia não tem percentil" do
            percentil 50 [] `shouldBe` Nothing
        it "independe da ordem de entrada" do
            percentil 50 [5, 1, 3, 2, 4] `shouldBe` Just 3
        it "p90 de 1..10 é 9 e p100 é o máximo" do
            percentil 90 [1 .. 10] `shouldBe` Just 9
            percentil 100 [1 .. 10] `shouldBe` Just 10
        it "p0 devolve o mínimo" do
            percentil 0 [7, 3, 9] `shouldBe` Just 3

    describe "resumir" do
        let resumo = resumir 2 [ok 10, ok 20, erro500 30, semConexao 40]
        it "conta requisições, vazão e falhas" do
            totalDeRequisicoes resumo `shouldBe` 4
            requisicoesPorSegundo resumo `shouldBe` 2
            (sucessos resumo, falhas resumo) `shouldBe` (2, 2)
            taxaDeFalhas resumo `shouldBe` 0.5
        it "agrupa por status, sem contar falhas de conexão" do
            porStatus resumo `shouldBe` Map.fromList [(200, 2), (500, 1)]
        it "calcula média e máximo" do
            latenciaMedia resumo `shouldBe` Just 25
            latenciaMaxima resumo `shouldBe` Just 40
        it "redirecionamento conta como sucesso" do
            ehSucesso (RespostaHttp 302) `shouldBe` True
            ehSucesso (RespostaHttp 404) `shouldBe` False
        it "rodada vazia não divide por zero" do
            taxaDeFalhas (resumir 0 []) `shouldBe` 0
            requisicoesPorSegundo (resumir 0 []) `shouldBe` 0

    describe "avaliar" do
        it "aprova dentro dos limites" do
            avaliar limitesPadrao (resumir 1 (replicate 100 (ok 50))) `shouldBe` Right ()
        it "reprova por falhas e por p99, listando cada motivo" do
            let ruim = resumir 1 (erro500 900 : replicate 9 (ok 900))
            either length (const 0) (avaliar limitesPadrao ruim) `shouldBe` 2
        it "reprova rodada sem nenhuma requisição" do
            avaliar limitesPadrao (resumir 1 []) `shouldBe` Left ["nenhuma requisição foi feita"]
