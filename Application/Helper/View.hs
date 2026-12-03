module Application.Helper.View
    ( classeSituacao
    , renderSituacao
    , renderEstado
    , formatarData
    , formatarDataHora
    , indicador
    , renderPaginacao
    , seletorDePapel
    , module Application.Domain.Types
    , module Application.Domain.Media
    , module Application.Domain.Conversao
    , module Application.Domain.Acesso
    , module Application.Domain.Relatorio
    , module Application.Domain.Cpf
    , module Application.Domain.Lgpd
    , module Application.Domain.Configuracao
    , module Application.Domain.Colecoes
    , module Application.Domain.Painel
    , module Application.Domain.Paginacao
    ) where

import IHP.ViewPrelude
import Data.Time.Format (defaultTimeLocale, formatTime)
import Data.Time.LocalTime (hoursToTimeZone, utcToLocalTime)
import Generated.Types
import Application.Domain.Types
import Application.Domain.Media
import Application.Domain.Conversao
import Application.Domain.Acesso
import Application.Domain.Relatorio
import Application.Domain.Cpf
import Application.Domain.Lgpd
import Application.Domain.Configuracao
import Application.Domain.Colecoes
import Application.Domain.Painel
import Application.Domain.Paginacao

classeSituacao :: Situacao -> Text
classeSituacao Aprovado = "bg-success"
classeSituacao Recuperacao = "bg-warning text-dark"
classeSituacao Reprovado = "bg-danger"
classeSituacao SemNotas = "bg-secondary"

renderSituacao :: Situacao -> Html
renderSituacao situacao = [hsx|<span class={"badge " <> classeSituacao situacao}>{descreverSituacao situacao}</span>|]

renderEstado :: EnrollmentStatus -> Html
renderEstado estado = [hsx|<span class={"badge " <> classe}>{descreverEstado estado}</span>|]
  where
    classe :: Text
    classe = case estado of
        Ativa -> "bg-primary"
        Encerrada -> "bg-light text-dark border"

formatarData :: UTCTime -> Text
formatarData = cs . formatTime defaultTimeLocale "%d/%m/%Y"

-- | Horário de Brasília (UTC-3; não há horário de verão desde 2019).
formatarDataHora :: UTCTime -> Text
formatarDataHora = cs . formatTime defaultTimeLocale "%d/%m/%Y %H:%M" . utcToLocalTime (hoursToTimeZone (-3))

renderPaginacao :: Pagina -> Text -> Html
renderPaginacao pagina caminho
    | pagina.totalDePaginas <= 1 = mempty
    | otherwise = [hsx|
        <nav class="d-flex align-items-center gap-3 my-3">
            {when (temAnterior pagina) (link (pagina.paginaAtual - 1) "← Anterior")}
            <span class="text-muted">Página {tshow pagina.paginaAtual} de {tshow pagina.totalDePaginas} · {tshow pagina.totalDeItens} no total</span>
            {when (temProxima pagina) (link (pagina.paginaAtual + 1) "Próxima →")}
        </nav>
    |]
  where
    link :: Int -> Text -> Html
    link numero rotulo = [hsx|<a class="btn btn-outline-secondary btn-sm" href={caminho <> "?pagina=" <> tshow numero}>{rotulo}</a>|]

indicador :: Text -> Text -> Html
indicador rotulo valor = [hsx|
    <div class="col-md-4">
        <div class="card h-100"><div class="card-body">
            <div class="text-muted small">{rotulo}</div>
            <div class="fs-4">{valor}</div>
        </div></div>
    </div>
|]

instance CanSelect Student where
    type SelectValue Student = Id Student
    selectValue student = student.id
    selectLabel student = student.name <> " (" <> student.registrationNumber <> ")"

instance CanSelect Course where
    type SelectValue Course = Id Course
    selectValue course = course.id
    selectLabel course = course.code <> " · " <> course.name

-- | Escrito à mão porque o 'selectField' do IHP gera o rótulo padrão a partir do
-- nome do campo, e o parser dele quebra com o sublinhado de @role_@.
seletorDePapel :: User -> Html
seletorDePapel user = [hsx|
    <div class="mb-3">
        <label class="form-label" for="user_role">Perfil</label>
        <select id="user_role" name="role_" class={"form-select" <> classeDeErro}>
            {forEach [minBound .. maxBound] opcao}
        </select>
        {forEach (maybeToList erro) mensagem}
    </div>
|]
  where
    erro = getValidationFailure #role_ user
    classeDeErro :: Text
    classeDeErro = if isJust erro then " is-invalid" else ""
    opcao papel = [hsx|<option value={inputValue papel} selected={papel == user.role_}>{descreverPapel papel}</option>|]
    mensagem texto = [hsx|<div class="invalid-feedback">{texto}</div>|]

instance CanSelect OpcaoMatricula where
    type SelectValue OpcaoMatricula = Id Enrollment
    selectValue opcao = opcao.matriculaDaOpcao.id
    selectLabel opcao = opcao.rotuloDaOpcao
