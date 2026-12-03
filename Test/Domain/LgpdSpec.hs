module Test.Domain.LgpdSpec where

import Test.Hspec
import IHP.Prelude
import qualified Data.Text as Text
import Data.Aeson (Value (..), toJSON)
import qualified Data.Aeson.KeyMap as KeyMap
import qualified Data.Vector as Vector
import Data.Time.Clock (UTCTime (..))
import Data.Time.Calendar (fromGregorian)
import Generated.Enums (AuditAction (..), EnrollmentStatus (..))
import Application.Domain.Types
import Application.Domain.Validacao (validarEmail, validarRa)
import Application.Domain.Lgpd

idDeExemplo :: Text
idDeExemplo = "148938cd-6a64-4c5d-bda5-807c32d6aad1"

instante :: UTCTime
instante = UTCTime (fromGregorian 2026 12 3) 0

ana :: Aluno
ana = Aluno { nomeAluno = "Ana Souza", emailAluno = "ana@escola.com", ra = "2026001" }

matriculaDaAna :: Matricula
matriculaDaAna = Matricula
    { aluno = ana
    , curso = Curso { codigoCurso = "PF101", nomeCurso = "Programação Funcional" }
    , semestre = "2026.2"
    , estado = Ativa
    , avaliacoes = [Avaliacao { descricao = "Prova", nota = 8, peso = 1 }]
    }

campo :: Text -> Value -> Maybe Value
campo nome (Object objeto) = KeyMap.lookup (fromString (cs nome)) objeto
campo _ _ = Nothing

tests :: Spec
tests = describe "Application.Domain.Lgpd" do
    describe "dadosAnonimos" do
        let anonimos = dadosAnonimos idDeExemplo
        it "não guarda nada da pessoa, só um sufixo do id do registro" do
            nomeAnonimo anonimos `shouldBe` "Aluno anonimizado"
            raAnonimo anonimos `shouldBe` "ANON-148938cd"
        it "o e-mail continua passando na validação, porque a coluna exige formato" do
            validarEmail (emailAnonimo anonimos) `shouldBe` Right (emailAnonimo anonimos)
        it "o RA anônimo não se confunde com um RA de verdade" do
            either (const True) (const False) (validarRa (raAnonimo anonimos)) `shouldBe` True
        it "registros diferentes ganham valores diferentes" do
            dadosAnonimos "aaaaaaaa-0000-0000-0000-000000000000" `shouldNotBe` anonimos
    describe "exportarDados" do
        let dados = DadosDoTitular { titular = ana, cpfDoTitular = Just "529.982.247-25", cadastradoEm = instante, geradoEm = instante }
            json = exportarDados dados [matriculaDaAna]
        it "traz os dados do titular, inclusive o CPF" do
            (campo "titular" json >>= campo "cpf") `shouldBe` Just (String "529.982.247-25")
            (campo "titular" json >>= campo "ra") `shouldBe` Just (String "2026001")
        it "traz cada matrícula com notas, média e situação" do
            case campo "matriculas" json of
                Just (Array matriculas) -> do
                    length matriculas `shouldBe` 1
                    (headMay (Vector.toList matriculas) >>= campo "situacao") `shouldBe` Just (String "Aprovado")
                    (headMay (Vector.toList matriculas) >>= campo "media") `shouldBe` Just (toJSON (8 :: Double))
                outro -> expectationFailure (cs ("matrículas fora do formato: " <> tshow outro))
        it "informa finalidade, base legal e compartilhamento" do
            map (\nome -> isJust (campo nome json)) ["finalidade", "base_legal", "compartilhamento"] `shouldBe` [True, True, True]
        it "sem CPF, o campo vem nulo" do
            (campo "titular" (exportarDados dados { cpfDoTitular = Nothing } []) >>= campo "cpf") `shouldBe` Just Null
    it "descreve cada evento da auditoria" do
        map descreverEvento [minBound .. maxBound] `shouldSatisfy` all (not . Text.null)
        descreverEvento VerCpf `shouldBe` "Viu o CPF completo"
