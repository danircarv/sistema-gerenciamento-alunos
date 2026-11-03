module Test.Domain.ColecoesSpec where

import Test.Hspec
import IHP.Prelude
import Application.Domain.Types
import Application.Domain.Media (situacaoDaMatricula)
import Application.Domain.Colecoes
import Test.Domain.RelatorioSpec (matriculas)

grupos :: PorSituacao [Matricula]
grupos = agruparPor situacaoDaMatricula matriculas

exemplo :: PorSituacao Int
exemplo = PorSituacao 1 2 3 4

tests :: Spec
tests = describe "Application.Domain.Colecoes (Functor)" do
    it "fmap length transforma grupos em contagens" do
        fmap length grupos `shouldBe` PorSituacao 1 1 1 1
    it "fmap aninhado: map dentro de fmap" do
        fmap (map (\matricula -> matricula.aluno.nomeAluno)) grupos
            `shouldBe` PorSituacao ["Ana"] ["Bruno"] ["Ana"] ["Carla"]
    it "lei da identidade: fmap id == id" do
        fmap id exemplo `shouldBe` exemplo
    it "lei da composição: fmap (f . g) == fmap f . fmap g" do
        fmap ((* 2) . (+ 1)) exemplo `shouldBe` (fmap (* 2) . fmap (+ 1)) exemplo
    it "Foldable permite somar e listar" do
        sum exemplo `shouldBe` 10
        paraPares exemplo `shouldBe` [(Aprovado, 1), (Recuperacao, 2), (Reprovado, 3), (SemNotas, 4)]
    it "taxa de aprovação ignora quem está sem notas" do
        taxaDeAprovacaoDe (PorSituacao 1 1 2 6) `shouldBe` Just 0.25
        taxaDeAprovacaoDe (PorSituacao 0 0 0 3) `shouldBe` Nothing
    it "fmap também vale para Maybe e listas" do
        fmap (+ 1) (Just 6) `shouldBe` Just (7 :: Int)
        fmap (fmap (* 10)) [Just 1, Nothing] `shouldBe` [Just 10, Nothing :: Maybe Int]
