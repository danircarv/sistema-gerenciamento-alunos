{-# LANGUAGE PackageImports #-}
module Application.Domain.Criptografia
    ( ChaveDeCriptografia
    , lerChave
    , tamanhoDoNonce
    , cifrarComNonce
    , decifrar
    ) where

import IHP.Prelude
import Control.Monad (guard)
import qualified Data.ByteString as ByteString
import Data.ByteArray (convert)
import Data.ByteArray.Encoding (Base (Base64), convertFromBase, convertToBase)
import "crypton" Crypto.Cipher.AES (AES256)
import "crypton" Crypto.Cipher.Types (AEAD, AEADMode (AEAD_GCM), AuthTag (..), aeadInit, aeadSimpleDecrypt, aeadSimpleEncrypt, cipherInit)
import "crypton" Crypto.Error (maybeCryptoError)

newtype ChaveDeCriptografia = ChaveDeCriptografia ByteString

lerChave :: Text -> Either Text ChaveDeCriptografia
lerChave base64 = case convertFromBase Base64 (cs base64 :: ByteString) of
    Right bytes | ByteString.length bytes == 32 -> Right (ChaveDeCriptografia bytes)
    Right _ -> Left "a chave precisa ter 32 bytes (AES-256)"
    Left _ -> Left "a chave precisa estar em base64"

tamanhoDoNonce, tamanhoDaEtiqueta :: Int
tamanhoDoNonce = 12
tamanhoDaEtiqueta = 16

-- | AES-256-GCM. O resultado guarda nonce, etiqueta de autenticação e texto
-- cifrado juntos, em base64. O nonce aleatório vem de fora porque gerá-lo é IO.
cifrarComNonce :: ChaveDeCriptografia -> ByteString -> Text -> Maybe Text
cifrarComNonce chave nonce texto = do
    aead <- prepararAead chave nonce
    let (AuthTag etiqueta, cifrado) = aeadSimpleEncrypt aead dadosAssociados (cs texto :: ByteString) tamanhoDaEtiqueta
    pure (cs (convertToBase Base64 (nonce <> convert etiqueta <> cifrado) :: ByteString))

-- | Devolve 'Nothing' com chave errada ou texto adulterado: o GCM confere a etiqueta.
decifrar :: ChaveDeCriptografia -> Text -> Maybe Text
decifrar chave base64 = do
    bytes <- either (const Nothing) Just (convertFromBase Base64 (cs base64 :: ByteString))
    let (nonce, resto) = ByteString.splitAt tamanhoDoNonce bytes
        (etiqueta, cifrado) = ByteString.splitAt tamanhoDaEtiqueta resto
    aead <- prepararAead chave nonce
    aberto <- aeadSimpleDecrypt aead dadosAssociados cifrado (AuthTag (convert etiqueta))
    pure (cs (aberto :: ByteString))

prepararAead :: ChaveDeCriptografia -> ByteString -> Maybe (AEAD AES256)
prepararAead (ChaveDeCriptografia chave) nonce = do
    guard (ByteString.length nonce == tamanhoDoNonce)
    cifra <- maybeCryptoError (cipherInit chave)
    maybeCryptoError (aeadInit AEAD_GCM cifra nonce)

dadosAssociados :: ByteString
dadosAssociados = "sistema-gerenciamento-alunos"
