module Test.Domain.CriptografiaSpec where

import Test.Hspec
import IHP.Prelude
import qualified Data.ByteString as ByteString
import qualified Data.Text as Text
import Application.Domain.Criptografia

chave, outraChave :: ChaveDeCriptografia
chave = either (error . cs) id (lerChave "RBpYSXuyVPOkxYzhQNsC/8kc34Dk/OgNUefPU7r7Oik=")
outraChave = either (error . cs) id (lerChave "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=")

nonce1, nonce2 :: ByteString
nonce1 = ByteString.replicate tamanhoDoNonce 1
nonce2 = ByteString.replicate tamanhoDoNonce 2

cifrar :: ByteString -> Text -> Text
cifrar nonce texto = fromMaybe (error "falha ao cifrar") (cifrarComNonce chave nonce texto)

tests :: Spec
tests = describe "Application.Domain.Criptografia" do
    it "decifra o que cifrou" do
        decifrar chave (cifrar nonce1 "52998224725") `shouldBe` Just "52998224725"
    it "o texto cifrado não contém o original" do
        Text.isInfixOf "52998224725" (cifrar nonce1 "52998224725") `shouldBe` False
    it "nonces diferentes geram cifras diferentes" do
        cifrar nonce1 "52998224725" `shouldNotBe` cifrar nonce2 "52998224725"
    it "chave errada não decifra" do
        decifrar outraChave (cifrar nonce1 "52998224725") `shouldBe` Nothing
    it "texto adulterado é recusado pela etiqueta do GCM" do
        let cifrado = cifrar nonce1 "52998224725"
            trocado = if Text.index cifrado 30 == 'A' then "B" else "A"
            adulterado = Text.take 30 cifrado <> trocado <> Text.drop 31 cifrado
        decifrar chave adulterado `shouldBe` Nothing
    it "o índice cego é sempre o mesmo para o mesmo texto e muda com a chave" do
        indiceCego chave "52998224725" `shouldBe` indiceCego chave "52998224725"
        indiceCego chave "52998224725" `shouldNotBe` indiceCego chave "11144477735"
        indiceCego chave "52998224725" `shouldNotBe` indiceCego outraChave "52998224725"
        Text.isInfixOf "52998224725" (indiceCego chave "52998224725") `shouldBe` False
    it "recusa chave com tamanho errado" do
        either (const True) (const False) (lerChave "c2hvcnQ=") `shouldBe` True
