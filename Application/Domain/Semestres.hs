module Application.Domain.Semestres
    ( proximoSemestre
    , semestresAPartirDe
    , proximosSemestres
    , semestreDaData
    , semestresDistintos
    ) where

import IHP.Prelude
import Data.Containers.ListUtils (nubOrd)
import Data.List (sortOn)
import Data.Ord (Down (..))
import Data.Time.Calendar (Day, toGregorian)
import qualified Data.Text as Text
import Text.Read (readMaybe)
import Application.Domain.Types

proximoSemestre :: Text -> Text
proximoSemestre semestre = case Text.splitOn "." semestre of
    [ano, "1"] -> ano <> ".2"
    [ano, "2"] | Just numero <- readMaybe (Text.unpack ano) -> tshow (numero + 1 :: Int) <> ".1"
    _ -> semestre

semestresAPartirDe :: Text -> [Text]
semestresAPartirDe = iterate proximoSemestre

proximosSemestres :: Int -> Text -> [Text]
proximosSemestres quantidade = take quantidade . semestresAPartirDe

semestreDaData :: Day -> Text
semestreDaData dia = tshow ano <> if mes <= 6 then ".1" else ".2"
  where
    (ano, mes, _) = toGregorian dia

semestresDistintos :: [Matricula] -> [Text]
semestresDistintos = sortOn Down . nubOrd . map semestre
