module Test.Domain.SemestresSpec where

import Test.Hspec
import IHP.Prelude
import Data.Time.Calendar (fromGregorian)
import Application.Domain.Media (classificarCom)
import Application.Domain.Types
import Application.Domain.Colecoes
import Application.Domain.Semestres
import Test.Domain.RelatorioSpec (matriculas)

tests :: Spec
tests = describe "Application.Domain.Semestres (avaliação preguiçosa)" do
    it "passa para o próximo semestre" do
        proximoSemestre "2026.1" `shouldBe` "2026.2"
        proximoSemestre "2026.2" `shouldBe` "2027.1"
    it "take consome só o começo de uma lista infinita" do
        take 3 (semestresAPartirDe "2026.2") `shouldBe` ["2026.2", "2027.1", "2027.2"]
        proximosSemestres 2 "2027.1" `shouldBe` ["2027.1", "2027.2"]
    it "takeWhile para assim que a condição falha, mesmo numa lista infinita" do
        length (takeWhile (< "2030") (semestresAPartirDe "2026.1")) `shouldBe` 8
    it "argumentos não usados não são avaliados" do
        classificarCom (error "não avaliado") (error "não avaliado") Nothing `shouldBe` SemNotas
    it "campos não usados de um registro não são avaliados" do
        aprovados (PorSituacao 1 (error "não avaliado") (error "não avaliado") (error "não avaliado")) `shouldBe` (1 :: Int)
    it "semestre da data" do
        semestreDaData (fromGregorian 2026 3 10) `shouldBe` "2026.1"
        semestreDaData (fromGregorian 2026 11 3) `shouldBe` "2026.2"
    it "semestres distintos do mais novo para o mais antigo" do
        semestresDistintos matriculas `shouldBe` ["2026.2"]
