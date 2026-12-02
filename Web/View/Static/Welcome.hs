module Web.View.Static.Welcome where
import Web.View.Prelude

data WelcomeView = WelcomeView
    { painel :: Painel
    , filtros :: Filtros
    , cursos :: [Curso]
    , configuracao :: Configuracao
    }

instance View WelcomeView where
    html WelcomeView { painel = Painel { .. }, .. } = [hsx|
        <h1>Painel</h1>
        <p class="text-muted">
            Cada aluno conta uma vez, pela média das suas matrículas ativas no filtro.
            Aprovação com média a partir de {formatarNota configuracao.notaDeAprovacao},
            recuperação a partir de {formatarNota configuracao.notaDeRecuperacao}.
        </p>

        <form method="GET" action={WelcomeAction} class="row g-2 align-items-end mb-4">
            <div class="col-md-3">
                <label class="form-label" for="filtro-curso">Curso</label>
                <select id="filtro-curso" name="curso" class="form-select">
                    <option value="">Todos</option>
                    {forEach cursos opcaoCurso}
                </select>
            </div>
            <div class="col-md-3">
                <label class="form-label" for="filtro-semestre">Semestre</label>
                <select id="filtro-semestre" name="semestre" class="form-select">
                    <option value="">Todos</option>
                    {forEach semestres opcaoSemestre}
                </select>
            </div>
            <div class="col-md-3">
                <label class="form-label" for="filtro-situacao">Situação em curso</label>
                <select id="filtro-situacao" name="situacao" class="form-select">
                    <option value="">Todas</option>
                    {forEach [minBound .. maxBound] opcaoSituacao}
                </select>
            </div>
            <div class="col-md-3">
                <button type="submit" class="btn btn-primary">Filtrar</button>
                <a href={WelcomeAction} class="btn btn-link">Limpar</a>
            </div>
        </form>

        <div class="row g-3 mb-4">
            {indicador "Alunos" (tshow (length desempenhos))}
            {indicador "Matrículas ativas" (tshow (length matriculasDoPainel))}
            {indicador "Notas lançadas" (tshow (length (todasAsAvaliacoes matriculasDoPainel)))}
            {indicador "Média geral dos alunos" (formatarMedia mediaDosAlunos)}
            {indicador "Alunos aprovados" (formatarPercentual (taxaDeAprovacaoDe contagem))}
            {indicador "Melhor desempenho" (melhor (headMay posicoes))}
        </div>

        <div class="row g-4">
            <div class="col-lg-7">
                <h2 class="h5">Ranking de alunos · {tshow configuracao.posicoesNoRanking} primeiros</h2>
                {renderRanking posicoes}

                <h2 class="h5 mt-4">Por curso</h2>
                <table class="table">
                    <thead>
                        <tr><th>Curso</th><th>Matrículas ativas</th><th>Média da turma</th><th>Aprovados</th></tr>
                    </thead>
                    <tbody>{forEach resumos renderResumo}</tbody>
                </table>
            </div>
            <div class="col-lg-5">
                <h2 class="h5">Alunos por situação em curso</h2>
                <table class="table">
                    <tbody>{forEach (paraPares contagem) renderContagem}</tbody>
                    <tfoot>
                        <tr><th>Total de alunos</th><th class="text-end">{tshow (sum contagem)}</th></tr>
                    </tfoot>
                </table>
                <h2 class="h6 mt-4">Em recuperação</h2>
                {renderNomes (map nomeDoAluno porSituacao.emRecuperacao)}
            </div>
        </div>
    |]
        where
            melhor Nothing = "—"
            melhor (Just Posicao { desempenhoDaPosicao, mediaDaPosicao }) =
                nomeDoAluno desempenhoDaPosicao <> " · " <> formatarNota mediaDaPosicao
            opcaoCurso Curso { codigoCurso, nomeCurso } = [hsx|
                <option value={codigoCurso} selected={filtros.filtroCurso == Just codigoCurso}>{codigoCurso} · {nomeCurso}</option>
            |]
            opcaoSemestre semestre = [hsx|
                <option value={semestre} selected={filtros.filtroSemestre == Just semestre}>{semestre}</option>
            |]
            opcaoSituacao situacao = [hsx|
                <option value={codigoSituacao situacao} selected={filtros.filtroSituacao == Just situacao}>{descreverSituacao situacao}</option>
            |]

nomeDoAluno :: DesempenhoAluno -> Text
nomeDoAluno desempenho = desempenho.alunoAvaliado.nomeAluno

renderRanking :: [Posicao] -> Html
renderRanking [] = [hsx|<p class="text-muted">Nenhum aluno com notas neste filtro.</p>|]
renderRanking posicoes = [hsx|
    <table class="table">
        <thead>
            <tr><th>#</th><th>Aluno</th><th>Cursos</th><th>Média</th><th>Situação em curso</th></tr>
        </thead>
        <tbody>{forEach posicoes renderPosicao}</tbody>
    </table>
|]

renderPosicao :: Posicao -> Html
renderPosicao Posicao { colocacao, desempenhoDaPosicao, mediaDaPosicao } = [hsx|
    <tr>
        <td>{tshow colocacao}º</td>
        <td>{nomeDoAluno desempenhoDaPosicao}</td>
        <td>{intercalate ", " (map (\matricula -> matricula.curso.codigoCurso) desempenhoDaPosicao.matriculasNoFiltro)}</td>
        <td>{formatarNota mediaDaPosicao}</td>
        <td>{renderSituacao desempenhoDaPosicao.situacaoDoAluno}</td>
    </tr>
|]

renderResumo :: ResumoCurso -> Html
renderResumo ResumoCurso { cursoDoResumo = Curso { codigoCurso, nomeCurso }, matriculados, mediaDaTurma, aprovadosNaTurma } = [hsx|
    <tr>
        <td>{codigoCurso} · {nomeCurso}</td>
        <td>{tshow matriculados}</td>
        <td>{formatarMedia mediaDaTurma}</td>
        <td>{tshow aprovadosNaTurma}</td>
    </tr>
|]

renderContagem :: (Situacao, Int) -> Html
renderContagem (situacao, total) = [hsx|
    <tr>
        <td>{renderSituacao situacao}</td>
        <td class="text-end">{tshow total}</td>
    </tr>
|]

renderNomes :: [Text] -> Html
renderNomes [] = [hsx|<p class="text-muted">Ninguém em recuperação.</p>|]
renderNomes nomes = [hsx|<ul>{forEach nomes renderNome}</ul>|]
  where
    renderNome nome = [hsx|<li>{nome}</li>|]
