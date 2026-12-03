-- | Regras da LGPD que não dependem de banco nem de IO: o que fica no lugar
-- dos dados de um aluno anonimizado, o que entra na cópia dos dados pedida
-- pelo titular e como cada evento da auditoria aparece na tela.
module Application.Domain.Lgpd
    ( DadosAnonimos (..)
    , dadosAnonimos
    , DadosDoTitular (..)
    , exportarDados
    , descreverEvento
    ) where

import IHP.Prelude
import qualified Data.Text as Text
import Data.Aeson (Value, object, (.=))
import Generated.Enums (AuditAction (..))
import Application.Domain.Types
import Application.Domain.Media (mediaDaMatricula, situacaoDaMatricula, descreverSituacao)
import Application.Domain.Relatorio (descreverEstado)

data DadosAnonimos = DadosAnonimos
    { nomeAnonimo :: Text
    , emailAnonimo :: Text
    , raAnonimo :: Text
    } deriving (Eq, Show)

-- | O que fica no lugar do nome, do e-mail e do RA. O sufixo vem do id do
-- registro, um UUID sorteado pelo banco que não diz nada sobre a pessoa; ele
-- só existe porque e-mail e RA são UNIQUE.
dadosAnonimos :: Text -> DadosAnonimos
dadosAnonimos idDoRegistro = DadosAnonimos
    { nomeAnonimo = "Aluno anonimizado"
    , emailAnonimo = "anonimo-" <> sufixo <> "@anonimizado.invalid"
    , raAnonimo = "ANON-" <> sufixo
    }
  where
    sufixo = Text.take 8 (Text.filter (/= '-') idDoRegistro)

data DadosDoTitular = DadosDoTitular
    { titular :: Aluno
    , cpfDoTitular :: Maybe Text
    , cadastradoEm :: UTCTime
    , geradoEm :: UTCTime
    } deriving (Eq, Show)

-- | A cópia dos dados que a escola entrega ao aluno que pede (art. 18, II e V,
-- da LGPD): tudo o que o sistema guarda sobre ele, num formato que outro
-- sistema consegue ler, junto com a finalidade e a base legal do tratamento.
exportarDados :: DadosDoTitular -> [Matricula] -> Value
exportarDados DadosDoTitular { titular = Aluno { nomeAluno, emailAluno, ra }, cpfDoTitular, cadastradoEm, geradoEm } matriculas = object
    [ "titular" .= object
        [ "nome" .= nomeAluno
        , "email" .= emailAluno
        , "ra" .= ra
        , "cpf" .= cpfDoTitular
        , "cadastrado_em" .= cadastradoEm
        ]
    , "matriculas" .= map matriculaEmJson matriculas
    , "finalidade" .= ("Gestão acadêmica: matrícula, notas e situação do aluno nos cursos." :: Text)
    , "base_legal" .= ("Cumprimento de obrigação legal e execução do contrato de ensino (LGPD, art. 7º, II e V)." :: Text)
    , "compartilhamento" .= ("Nenhum. O sistema não envia dados a terceiros." :: Text)
    , "gerado_em" .= geradoEm
    ]

matriculaEmJson :: Matricula -> Value
matriculaEmJson matricula@Matricula { curso = Curso { codigoCurso, nomeCurso }, semestre, estado, avaliacoes } = object
    [ "curso" .= (codigoCurso <> " · " <> nomeCurso)
    , "semestre" .= semestre
    , "estado" .= descreverEstado estado
    , "notas" .= [object ["descricao" .= descricao, "nota" .= nota, "peso" .= peso] | Avaliacao { descricao, nota, peso } <- avaliacoes]
    , "media" .= mediaDaMatricula matricula
    , "situacao" .= descreverSituacao (situacaoDaMatricula matricula)
    ]

descreverEvento :: AuditAction -> Text
descreverEvento = \case
    VerCpf -> "Viu o CPF completo"
    CadastrarAluno -> "Cadastrou o aluno"
    EditarAluno -> "Editou o aluno"
    ExportarDados -> "Exportou os dados do aluno"
    AnonimizarAluno -> "Anonimizou o aluno"
    ExcluirAluno -> "Excluiu o aluno"
