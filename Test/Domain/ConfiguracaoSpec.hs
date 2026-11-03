module Test.Domain.ConfiguracaoSpec where

import Test.Hspec
import IHP.Prelude
import Application.Domain.Types
import Application.Domain.Configuracao
import Test.Domain.RelatorioSpec (matriculas)

exigente :: Configuracao
exigente = configuracaoPadrao { notaDeAprovacao = 9, notaDeRecuperacao = 8 }

tests :: Spec
tests = describe "Application.Domain.Configuracao (Reader)" do
    it "a mesma média muda de situação conforme a configuração lida" do
        runReader (classificarConfigurado (Just 8.5)) configuracaoPadrao `shouldBe` Aprovado
        runReader (classificarConfigurado (Just 8.5)) exigente `shouldBe` Recuperacao
    it "mapM no Reader classifica todas as matrículas com a mesma configuração" do
        runReader (mapM situacaoConfigurada matriculas) configuracaoPadrao
            `shouldBe` [Aprovado, Reprovado, Recuperacao, SemNotas]
        runReader (mapM situacaoConfigurada matriculas) exigente
            `shouldBe` [Recuperacao, Reprovado, Reprovado, SemNotas]
    it "asks lê um campo da configuração" do
        runReader (asks posicoesNoRanking) configuracaoPadrao `shouldBe` 5
