module Test.Domain.CpfSpec where

import Test.Hspec
import IHP.Prelude
import Application.Domain.Types
import Application.Domain.Cpf

tests :: Spec
tests = describe "Application.Domain.Cpf" do
    it "aceita CPF válido com ou sem pontuação e devolve só os dígitos" do
        validarCpf "529.982.247-25" `shouldBe` Right "52998224725"
        validarCpf "52998224725" `shouldBe` Right "52998224725"
    it "recusa dígito verificador errado, tamanho errado e dígitos repetidos" do
        validarCpf "529.982.247-24" `shouldBe` Left (CpfInvalido "529.982.247-24")
        validarCpf "1234" `shouldBe` Left (CpfInvalido "1234")
        validarCpf "111.111.111-11" `shouldBe` Left (CpfInvalido "111.111.111-11")
        validarCpf "529a982b247c25" `shouldBe` Left (CpfInvalido "529a982b247c25")
    it "calcula os dígitos verificadores" do
        digitosVerificadores [5, 2, 9, 9, 8, 2, 2, 4, 7] `shouldBe` [2, 5]
    it "formata e mascara" do
        formatarCpf "52998224725" `shouldBe` "529.982.247-25"
        mascararCpf "52998224725" `shouldBe` "***.982.247-**"
