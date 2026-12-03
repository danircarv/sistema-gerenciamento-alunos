{- buiding test -}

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
import qualified Test.Domain.ErrosSpec
import qualified Test.Domain.LgpdSpec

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
    Test.Domain.ErrosSpec.tests
    Test.Domain.LgpdSpec.tests
