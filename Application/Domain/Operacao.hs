{-# LANGUAGE ExistentialQuantification #-}
-- | A mônada de erros da aplicação.
--
-- Uma 'Operacao' faz IO e termina em @Right valor@ ou @Left ErroAplicacao@;
-- ela nunca deixa uma exceção conhecida escapar para virar página 500.
-- Os passos se encadeiam com @do@ e o primeiro 'Left' interrompe o resto.
--
-- Este módulo não depende do IHP nem do banco, por isso os testes unitários
-- exercitam as mesmas funções que os controllers usam.
module Application.Domain.Operacao
    ( Operacao
    , executar
    , comResultado
    , falhar
    , exigir
    , garantir
    , encontrar
    , recuperar
    , Conversor (..)
    , protegerCom
    ) where

import IHP.Prelude
import qualified Control.Exception as Exception
import Control.Monad.Trans.Except (ExceptT (..), catchE, except, runExceptT, throwE)
import qualified Data.Bifunctor as Bifunctor
import Application.Domain.Erros (ErroAplicacao (..))

type Operacao = ExceptT ErroAplicacao IO

executar :: Operacao a -> IO (Either ErroAplicacao a)
executar = runExceptT

-- | Roda a operação e entrega o resultado a uma das duas continuações.
-- É a forma que os controllers usam: cada ramo decide a resposta HTTP.
comResultado :: Operacao a -> (ErroAplicacao -> IO r) -> (a -> IO r) -> IO r
comResultado operacao seErro seOk = runExceptT operacao >>= either seErro seOk

falhar :: Monad m => ErroAplicacao -> ExceptT ErroAplicacao m a
falhar = throwE

-- | Traz um 'Either' de uma regra de domínio para dentro da operação,
-- convertendo o erro específico da regra num 'ErroAplicacao'.
exigir :: Monad m => (erro -> ErroAplicacao) -> Either erro a -> ExceptT ErroAplicacao m a
exigir converter = except . Bifunctor.first converter

-- | Interrompe com o erro dado quando a condição é falsa.
garantir :: Monad m => ErroAplicacao -> Bool -> ExceptT ErroAplicacao m ()
garantir erro condicao = unless condicao (throwE erro)

-- | Transforma a ausência de um valor em 'NaoEncontrado'.
encontrar :: Monad m => Text -> Maybe a -> ExceptT ErroAplicacao m a
encontrar oQue = maybe (throwE (NaoEncontrado oQue)) pure

-- | Tenta um caminho alternativo quando a operação falha.
recuperar :: Monad m => ExceptT ErroAplicacao m a -> (ErroAplicacao -> ExceptT ErroAplicacao m a) -> ExceptT ErroAplicacao m a
recuperar = catchE

-- | Converte um tipo de exceção num 'ErroAplicacao'.
data Conversor = forall excecao. Exception.Exception excecao => Conversor (excecao -> ErroAplicacao)

-- | Executa uma ação de IO e transforma em 'Left' só as exceções listadas.
-- As outras passam direto: o IHP usa exceções para encerrar a requisição
-- (redirecionar, renderizar) e elas não podem ser engolidas.
protegerCom :: [Conversor] -> IO a -> Operacao a
protegerCom conversores acao = ExceptT ((Right <$> acao) `Exception.catches` map paraHandler conversores)
  where
    paraHandler (Conversor converter) = Exception.Handler (pure . Left . converter)
