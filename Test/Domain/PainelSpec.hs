module Test.Domain.PainelSpec where

import Test.Hspec
import IHP.Prelude
import Application.Domain.Types
import Application.Domain.Configuracao
import Application.Domain.Colecoes
import Application.Domain.Painel
import Test.Domain.RelatorioSpec (matriculas, pf, bd)

painel :: Filtros -> Painel
painel filtros = runReader (montarPainel [bd, pf] filtros matriculas) configuracaoPadrao

nomes :: [Posicao] -> [Text]
nomes = map (\posicao -> posicao.matriculaDaPosicao.aluno.nomeAluno)

tests :: Spec
tests = describe "Application.Domain.Painel" do
    it "lê filtros da URL usando Maybe, descartando valores vazios ou inválidos" do
        lerFiltros (Just "PF101") (Just "") (Just "reprovado") `shouldBe` Filtros (Just "PF101") Nothing (Just Reprovado)
        lerFiltros Nothing (Just "2026/2") (Just "xyz") `shouldBe` semFiltros
    it "ranking ordena pela média e numera a partir de 1" do
        let posicoes = runReader (ranking matriculas) configuracaoPadrao
        map colocacao posicoes `shouldBe` [1, 2, 3]
        nomes posicoes `shouldBe` ["Ana", "Bruno", "Ana"]
    it "ranking respeita o tamanho configurado" do
        length (runReader (ranking matriculas) configuracaoPadrao { posicoesNoRanking = 2 }) `shouldBe` 2
    it "filtra por curso e por situação" do
        length (painel semFiltros { filtroCurso = Just "PF101" }).filtradas `shouldBe` 3
        nomes (painel semFiltros { filtroSituacao = Just Reprovado }).posicoes `shouldBe` ["Ana"]
    it "contagem por situação e resumo só dos cursos filtrados" do
        (painel semFiltros).contagem `shouldBe` PorSituacao 1 1 1 1
        length (painel semFiltros { filtroCurso = Just "BD201" }).resumos `shouldBe` 1
        (painel semFiltros).alunosNoFiltro `shouldBe` 3
