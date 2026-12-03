-- | Testes unitários: só funções puras e a mônada de erros, sem banco.
-- Rodam com `nix flake check --impure`. Os testes com banco ficam em Test/Integration.hs.
module Main where

import Test.Hspec
import IHP.Prelude

import qualified Test.Domain.MediaSpec
import qualified Test.Domain.ValidacaoSpec
import qualified Test.Domain.AcessoSpec
import qualified Test.Domain.RelatorioSpec
import qualified Test.Domain.CpfSpec
import qualified Test.Domain.CriptografiaSpec
import qualified Test.Domain.ConfiguracaoSpec
import qualified Test.Domain.ColecoesSpec
import qualified Test.Domain.SemestresSpec
import qualified Test.Domain.PipelineMatriculaSpec
import qualified Test.Domain.PainelSpec
import qualified Test.Domain.ExclusaoSpec
import qualified Test.Domain.ErrosSpec
import qualified Test.Domain.OperacaoSpec
import qualified Test.Stress.EstatisticaSpec

main :: IO ()
main = hspec do
    Test.Domain.MediaSpec.tests
    Test.Domain.ValidacaoSpec.tests
    Test.Domain.AcessoSpec.tests
    Test.Domain.RelatorioSpec.tests
    Test.Domain.CpfSpec.tests
    Test.Domain.CriptografiaSpec.tests
    Test.Domain.ConfiguracaoSpec.tests
    Test.Domain.ColecoesSpec.tests
    Test.Domain.SemestresSpec.tests
    Test.Domain.PipelineMatriculaSpec.tests
    Test.Domain.PainelSpec.tests
    Test.Domain.ExclusaoSpec.tests
    Test.Domain.ErrosSpec.tests
    Test.Domain.OperacaoSpec.tests
    Test.Stress.EstatisticaSpec.tests
