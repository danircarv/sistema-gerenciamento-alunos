module Application.Domain.Colecoes
    ( PorSituacao (..)
    , naSituacao
    , paraPares
    , agruparPor
    , taxaDeAprovacaoDe
    ) where

import IHP.Prelude
import Application.Domain.Types

data PorSituacao a = PorSituacao
    { aprovados :: a
    , emRecuperacao :: a
    , reprovados :: a
    , semNotas :: a
    } deriving (Eq, Show)

instance Functor PorSituacao where
    fmap f (PorSituacao a r p s) = PorSituacao (f a) (f r) (f p) (f s)

instance Foldable PorSituacao where
    foldr f inicial (PorSituacao a r p s) = f a (f r (f p (f s inicial)))

naSituacao :: Situacao -> PorSituacao a -> a
naSituacao Aprovado = aprovados
naSituacao Recuperacao = emRecuperacao
naSituacao Reprovado = reprovados
naSituacao SemNotas = semNotas

paraPares :: PorSituacao a -> [(Situacao, a)]
paraPares grupos = [(situacao, naSituacao situacao grupos) | situacao <- [minBound .. maxBound]]

agruparPor :: (item -> Situacao) -> [item] -> PorSituacao [item]
agruparPor situacaoDe itens = PorSituacao (da Aprovado) (da Recuperacao) (da Reprovado) (da SemNotas)
  where
    da situacao = filter ((== situacao) . situacaoDe) itens

taxaDeAprovacaoDe :: PorSituacao Int -> Maybe Double
taxaDeAprovacaoDe contagem
    | avaliadas == 0 = Nothing
    | otherwise = Just (fromIntegral (aprovados contagem) / fromIntegral avaliadas)
  where
    avaliadas = sum contagem - semNotas contagem
