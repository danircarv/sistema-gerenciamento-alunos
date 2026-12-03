module Test.Domain.PainelSpec where

import Test.Hspec
import IHP.Prelude
import Generated.Enums (EnrollmentStatus (..))
import Application.Domain.Types
import Application.Domain.Configuracao
import Application.Domain.Colecoes
import Application.Domain.Painel
import Test.Domain.RelatorioSpec (matriculas, matricula, avaliacao, novoAluno, ana, bruno, carla, pf, bd)

diego :: Aluno
diego = novoAluno "Diego" "2026004"

alunos :: [Aluno]
alunos = [ana, bruno, carla, diego]

-- | Matrícula antiga de Bruno, já trocada: só histórico, não entra no painel.
encerrada :: Matricula
encerrada = (matricula bruno bd [avaliacao 10 1]) { estado = Encerrada }

painel :: Filtros -> Painel
painel filtros = runReader (montarPainel [bd, pf] alunos filtros (encerrada : matriculas)) configuracaoPadrao

nomes :: [Posicao] -> [Text]
nomes = map (\posicao -> posicao.desempenhoDaPosicao.alunoAvaliado.nomeAluno)

mediaDe :: Aluno -> Painel -> Maybe Double
mediaDe alvo resultado =
    find (\desempenho -> desempenho.alunoAvaliado == alvo) resultado.desempenhos >>= (.mediaDoAluno)

tests :: Spec
tests = describe "Application.Domain.Painel (conta alunos, não matrículas)" do
    it "lê filtros da URL usando Maybe, descartando valores vazios ou inválidos" do
        lerFiltros (Just "PF101") (Just "") (Just "reprovado") `shouldBe` Filtros (Just "PF101") Nothing (Just Reprovado)
        lerFiltros Nothing (Just "2026/2") (Just "xyz") `shouldBe` semFiltros
    it "cada aluno conta uma vez, mesmo com duas matrículas" do
        length (painel semFiltros).desempenhos `shouldBe` 4
        sum (painel semFiltros).contagem `shouldBe` 4
    it "a média do aluno é a média das suas matrículas" do
        mediaDe ana (painel semFiltros) `shouldBe` Just 6.25
    it "sem filtro, aluno sem matrícula entra como sem notas" do
        (painel semFiltros).contagem `shouldBe` PorSituacao 0 2 0 2
    it "com filtro de curso, só entram os alunos do curso e a média usa só aquele curso" do
        length (painel semFiltros { filtroCurso = Just "PF101" }).desempenhos `shouldBe` 3
        mediaDe ana (painel semFiltros { filtroCurso = Just "BD201" }) `shouldBe` Just 4
        (painel semFiltros { filtroCurso = Just "BD201" }).contagem `shouldBe` PorSituacao 0 0 1 0
    it "matrícula encerrada fica fora das contas" do
        mediaDe bruno (painel semFiltros) `shouldBe` Just 6
        length (painel semFiltros).matriculasDoPainel `shouldBe` 4
    it "filtra pela situação do aluno" do
        nomes (painel semFiltros { filtroSituacao = Just Recuperacao }).posicoes `shouldBe` ["Ana", "Bruno"]
        length (painel semFiltros { filtroSituacao = Just SemNotas }).desempenhos `shouldBe` 2
    it "ranking tem um aluno por linha, numerado a partir de 1" do
        let posicoes = (painel semFiltros).posicoes
        map colocacao posicoes `shouldBe` [1, 2]
        nomes posicoes `shouldBe` ["Ana", "Bruno"]
    it "ranking respeita o tamanho configurado" do
        let configuracao = configuracaoPadrao { posicoesNoRanking = 1 }
            desempenhos = (painel semFiltros).desempenhos
        length (runReader (ranking desempenhos) configuracao) `shouldBe` 1
    it "resumo só dos cursos filtrados" do
        length (painel semFiltros { filtroCurso = Just "BD201" }).resumos `shouldBe` 1
