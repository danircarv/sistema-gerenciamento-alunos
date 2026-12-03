module Test.Domain.OperacaoSpec where

import Test.Hspec
import IHP.Prelude
import qualified Control.Exception as Exception
import Data.IORef (newIORef, modifyIORef, readIORef)
import Control.Monad.Trans.Class (lift)
import Application.Domain.Types
import Application.Domain.Erros
import Application.Domain.Operacao
import Application.Domain.Validacao (validarNota, validarPeso)

-- | Exceção usada para simular uma falha do banco.
newtype BancoCaiu = BancoCaiu Text deriving (Show)

instance Exception.Exception BancoCaiu

protegido :: IO a -> Operacao a
protegido = protegerCom [Conversor \(BancoCaiu detalhe) -> FalhaNoBanco detalhe]

tests :: Spec
tests = describe "Application.Domain.Operacao (ExceptT)" do
    describe "encadeamento" do
        it "passos bem-sucedidos produzem Right com o valor final" do
            resultado <- executar do
                nota <- exigir ErroDeValidacao (validarNota 8)
                peso <- exigir ErroDeValidacao (validarPeso 2)
                pure (nota * peso)
            resultado `shouldBe` Right 16
        it "o primeiro erro interrompe os passos seguintes" do
            efeitos <- newIORef ([] :: [Text])
            let passo nome = lift (modifyIORef efeitos (nome :))
            resultado <- executar do
                passo "um"
                _ <- falhar (NaoEncontrado "aluno")
                passo "dois"
            resultado `shouldBe` Left (NaoEncontrado "aluno")
            readIORef efeitos `shouldReturn` ["um"]
        it "comResultado escolhe a continuação pelo resultado" do
            comResultado (falhar FalhaDeCriptografia) (pure . mensagemDoErro) (const (pure "ok"))
                `shouldReturn` "Não foi possível proteger o dado sensível. Nada foi salvo."
            comResultado (pure ()) (pure . mensagemDoErro) (const (pure "ok")) `shouldReturn` "ok"

    describe "exigir, garantir e encontrar" do
        it "exigir converte o erro de uma regra pura" do
            executar (exigir ErroDeValidacao (validarNota 11)) `shouldReturn` Left (ErroDeValidacao (NotaForaDoIntervalo 11))
            executar (exigir ErroDeValidacao (validarNota 7)) `shouldReturn` Right 7
        it "garantir só falha quando a condição é falsa" do
            executar (garantir (NaoEncontrado "x") True) `shouldReturn` Right ()
            executar (garantir (NaoEncontrado "x") False) `shouldReturn` Left (NaoEncontrado "x")
        it "encontrar transforma Nothing em NaoEncontrado" do
            executar (encontrar "curso" (Just 'c')) `shouldReturn` Right 'c'
            executar (encontrar "curso" (Nothing :: Maybe Char)) `shouldReturn` Left (NaoEncontrado "curso")

    describe "recuperar" do
        it "segue por outro caminho quando a operação falha" do
            executar (falhar (NaoEncontrado "a") `recuperar` \_ -> pure "padrão") `shouldReturn` (Right "padrão" :: Either ErroAplicacao Text)
        it "não roda o tratamento quando não houve erro" do
            executar (pure "original" `recuperar` \_ -> pure "padrão") `shouldReturn` (Right "original" :: Either ErroAplicacao Text)
        it "pode decidir pelo tipo do erro e repassar os outros" do
            let soNaoEncontrado = \case
                    NaoEncontrado _ -> pure (0 :: Int)
                    outro -> falhar outro
            executar (falhar (NaoEncontrado "x") `recuperar` soNaoEncontrado) `shouldReturn` Right 0
            executar (falhar FalhaDeCriptografia `recuperar` soNaoEncontrado) `shouldReturn` Left FalhaDeCriptografia

    describe "protegerCom" do
        it "deixa o valor passar quando não há exceção" do
            executar (protegido (pure 'x')) `shouldReturn` Right 'x'
        it "converte a exceção listada em Left, sem derrubar o processo" do
            executar (protegido (Exception.throwIO (BancoCaiu "timeout") :: IO ()))
                `shouldReturn` Left (FalhaNoBanco "timeout")
        it "não engole exceções que não estão na lista" do
            executar (protegido (Exception.throwIO (Exception.ErrorCall "outra") :: IO ()))
                `shouldThrow` (\(Exception.ErrorCall mensagem) -> mensagem == "outra")
