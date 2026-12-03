module Application.Domain.Acesso
    ( Recurso (..)
    , Acao (..)
    , podeAcessar
    , podeVerCpfCompleto
    , mensagemDeAcessoNegado
    , descreverPapel
    , descreverRecurso
    ) where

import IHP.Prelude
import Generated.Enums (UserRole (..))

data Recurso
    = Alunos
    | Cursos
    | Matriculas
    | Notas
    | Usuarios
    | Auditoria
    deriving (Eq, Show, Enum, Bounded)

data Acao
    = Ler
    | Escrever
    deriving (Eq, Show, Enum, Bounded)

podeAcessar :: UserRole -> Recurso -> Acao -> Bool
podeAcessar Admin _ _ = True
podeAcessar Professor Usuarios _ = False
podeAcessar Professor Auditoria _ = False
podeAcessar Professor _ Ler = True
podeAcessar Professor Notas Escrever = True
podeAcessar Professor _ Escrever = False

podeVerCpfCompleto :: UserRole -> Bool
podeVerCpfCompleto Admin = True
podeVerCpfCompleto Professor = False

mensagemDeAcessoNegado :: UserRole -> Recurso -> Text
mensagemDeAcessoNegado papel recurso
    | podeAcessar papel recurso Ler = "O perfil " <> descreverPapel papel <> " só pode consultar " <> descreverRecurso recurso <> "."
    | otherwise = "O perfil " <> descreverPapel papel <> " não tem acesso a " <> descreverRecurso recurso <> "."

descreverPapel :: UserRole -> Text
descreverPapel Admin = "Administrador"
descreverPapel Professor = "Professor"

descreverRecurso :: Recurso -> Text
descreverRecurso Alunos = "alunos"
descreverRecurso Cursos = "cursos"
descreverRecurso Matriculas = "matrículas"
descreverRecurso Notas = "notas"
descreverRecurso Usuarios = "usuários"
descreverRecurso Auditoria = "registros de auditoria"
