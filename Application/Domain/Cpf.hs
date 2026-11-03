module Application.Domain.Cpf
    ( validarCpf
    , digitosVerificadores
    , formatarCpf
    , mascararCpf
    ) where

import IHP.Prelude
import Data.Char (digitToInt, isDigit)
import qualified Data.Text as Text
import Application.Domain.Types

validarCpf :: Text -> Either ErroValidacao Text
validarCpf valor
    | Text.all (\caractere -> isDigit caractere || caractere `elem` (".- " :: String)) valor
    , length numeros == 11
    , not (todosIguais numeros)
    , drop 9 numeros == digitosVerificadores (take 9 numeros)
    = Right (Text.filter isDigit valor)
    | otherwise = Left (CpfInvalido valor)
  where
    numeros = map digitToInt (filter isDigit (Text.unpack valor))
    todosIguais [] = True
    todosIguais (primeiro : resto) = all (== primeiro) resto

digitosVerificadores :: [Int] -> [Int]
digitosVerificadores base = [primeiro, segundo]
  where
    primeiro = digito base
    segundo = digito (base <> [primeiro])
    digito numeros = case sum (zipWith (*) numeros [length numeros + 1, length numeros .. 2]) `mod` 11 of
        resto | resto < 2 -> 0
              | otherwise -> 11 - resto

formatarCpf :: Text -> Text
formatarCpf cpf = case partes cpf of
    Just (a, b, c, d) -> a <> "." <> b <> "." <> c <> "-" <> d
    Nothing -> cpf

mascararCpf :: Text -> Text
mascararCpf cpf = case partes cpf of
    Just (_, b, c, _) -> "***." <> b <> "." <> c <> "-**"
    Nothing -> "***"

partes :: Text -> Maybe (Text, Text, Text, Text)
partes cpf
    | Text.length cpf == 11 = Just (Text.take 3 cpf, Text.take 3 (Text.drop 3 cpf), Text.take 3 (Text.drop 6 cpf), Text.drop 9 cpf)
    | otherwise = Nothing
