module Test.Domain.PainelSpec where

import Test.Hspec
import IHP.Prelude
import Generated.Enums (EnrollmentStatus (..))
import Application.Domain.Types
import Application.Domain.Configuracao
import Application.Domain.Colecoes
import Application.Domain.Painel
import Test.Domain.RelatorioSpec (matriculas, matricula, avaliacao, pf, bd, ana, bruno, carla)

alunos :: [Aluno]
alunos = [ana, bruno, carla]

painel :: Filtros -> Painel
painel filtros = runReader (montarPainel [bd, pf] alunos filtros matriculas) configuracaoPadrao

nomes :: [Posicao] -> [Text]
nomes = map (\posicao -> posicao.desempenhoDaPosicao.alunoAvaliado.nomeAluno)

desempenhosCom :: Filtros -> [DesempenhoAluno]
desempenhosCom filtros = runReader (aplicarFiltros filtros alunos matriculas) configuracaoPadrao

tests :: Spec
tests = describe "Application.Domain.Painel" do
    it "lê filtros da URL usando Maybe, descartando valores vazios ou inválidos" do
        lerFiltros (Just "PF101") (Just "") (Just "reprovado") `shouldBe` Filtros (Just "PF101") Nothing (Just Reprovado)
        lerFiltros Nothing (Just "2026/2") (Just "xyz") `shouldBe` semFiltros
    it "códigos de situação vão e voltam" do
        map (lerSituacao . codigoSituacao) [minBound .. maxBound] `shouldBe` map Just [minBound .. maxBound]
    it "cada aluno conta uma vez, com a média das suas matrículas" do
        map (\desempenho -> (desempenho.alunoAvaliado.nomeAluno, desempenho.mediaDoAluno)) (desempenhosCom semFiltros)
            `shouldBe` [("Ana", Just 6.25), ("Bruno", Just 6), ("Carla", Nothing)]
    it "ranking ordena pela média, numera a partir de 1 e ignora quem não tem nota" do
        let posicoes = runReader (ranking (desempenhosCom semFiltros)) configuracaoPadrao
        map colocacao posicoes `shouldBe` [1, 2]
        nomes posicoes `shouldBe` ["Ana", "Bruno"]
    it "ranking respeita o tamanho configurado" do
        length (runReader (ranking (desempenhosCom semFiltros)) configuracaoPadrao { posicoesNoRanking = 1 }) `shouldBe` 1
    it "filtra por curso e por situação" do
        length (painel semFiltros { filtroCurso = Just "PF101" }).desempenhos `shouldBe` 3
        nomes (painel semFiltros { filtroCurso = Just "PF101", filtroSituacao = Just Aprovado }).posicoes `shouldBe` ["Ana"]
    it "matrícula encerrada não entra no painel" do
        let encerrada = (matricula ana pf [avaliacao 8 1]) { estado = Encerrada }
            soComEncerrada = runReader (aplicarFiltros semFiltros { filtroCurso = Just "PF101" } [ana] [encerrada]) configuracaoPadrao
        soComEncerrada `shouldBe` []
    it "contagem por situação e resumo só dos cursos filtrados" do
        (painel semFiltros).contagem `shouldBe` PorSituacao 0 2 0 1
        length (painel semFiltros { filtroCurso = Just "BD201" }).resumos `shouldBe` 1
        (painel semFiltros).semestres `shouldBe` ["2026.2"]
