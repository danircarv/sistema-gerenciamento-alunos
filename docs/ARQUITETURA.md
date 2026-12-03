# Arquitetura do Sistema de Gerenciamento de Alunos

Aplicação web em Haskell com o framework IHP 1.6 e PostgreSQL. Cadastra alunos,
cursos, matrículas e notas, calcula média ponderada e situação, e controla acesso por
perfil (administrador e professor).

Este documento descreve como o código está organizado e por quê. As decisões estão
registradas uma a uma em [`docs/adr/`](adr/).

## Visão geral

```mermaid
flowchart LR
    Navegador -- HTTP --> Web
    subgraph Web["Web/ (IHP)"]
        Rotas --> Controllers --> Views
    end
    Controllers -- "Operacao (ExceptT)" --> Operacoes["Application/Operacoes.hs"]
    Controllers -- "funções puras" --> Dominio["Application/Domain/"]
    Operacoes -- "regras puras" --> Dominio
    Operacoes -- "noBanco / emTransacao" --> Postgres[("PostgreSQL\nFK, UNIQUE, CHECK, ENUM")]
```

O sistema tem três camadas, e a dependência vai sempre de fora para dentro:

| Camada | Pasta | Faz IO? | Responsabilidade |
|---|---|---|---|
| Web | `Web/` | Sim | Rotas tipadas, controllers, views HSX, sessão e permissões. Não contém regra de negócio. |
| Operações | `Application/Operacoes.hs` | Sim | Casos de uso que tocam o banco (matricular, trocar matrícula, excluir). Combinam regras puras com acesso ao banco dentro da mônada `Operacao`. |
| Domínio | `Application/Domain/` | Não | Regras de negócio em funções puras: média, situação, validação, pipeline de matrícula, regras de exclusão, painel. |
| Banco | `Application/Schema.sql` | — | Última linha de defesa: as mesmas regras viram `CHECK`, `UNIQUE` e chaves estrangeiras. |

## Módulos do domínio

| Módulo | Conteúdo | Recurso de Haskell em destaque |
|---|---|---|
| `Types` | `Aluno`, `Curso`, `Avaliacao`, `Matricula`, `Situacao`, `ErroValidacao` | Tipos algébricos e records |
| `Validacao` | Nota, peso, e-mail, RA, semestre, senha | `Either` para validação |
| `Cpf`, `Criptografia` | Dígitos verificadores, AES-256-GCM | `Maybe` para falha sem exceção |
| `Media` | Média ponderada, arredondamento escolar, situação | Closures e currying (`calculadoraComPesos`) |
| `Relatorio`, `Colecoes` | Estatísticas em uma passada, agrupamento por situação | `foldl'`, `Functor`/`Foldable` próprios |
| `Configuracao`, `Painel` | Cortes de aprovação, ranking, filtros | `Reader` |
| `Semestres` | Próximos semestres | Avaliação preguiçosa (lista infinita) |
| `PipelineMatricula` | Formato → duplicidade → limite | Estilo de passagem de continuação (CPS) |
| `Exclusao` | Quando aluno, curso, matrícula ou usuário podem ser excluídos | `Either` com motivo tipado |
| `Erros` | `ErroAplicacao`, gravidade, tradução de restrições do banco | Soma de tipos de erro |
| `Operacao` | A mônada de erros e seus combinadores | `ExceptT ErroAplicacao IO` |
| `Conversao` | Records do IHP → tipos do domínio | — |

O domínio não importa nada do banco nem do servidor web. Por isso os 135 testes
unitários rodam sem Postgres, em milissegundos.

## Tratamento de erros

O objetivo é que nenhum erro previsível vire página 500. Todo erro é um valor do tipo
`ErroAplicacao`, e cada camada contribui com o seu tipo específico:

```haskell
data ErroAplicacao
    = ErroDeValidacao ErroValidacao   -- campo inválido
    | ErroDeMatricula ErroMatricula   -- regra do pipeline de matrícula
    | ErroDeExclusao ErroExclusao     -- exclusão que apagaria histórico
    | NaoEncontrado Text
    | RestricaoDoBanco Text           -- CHECK/UNIQUE/FK violada, reconhecida pelo nome
    | FalhaNoBanco Text               -- banco fora do ar, timeout
    | FalhaDeCriptografia
```

### A mônada `Operacao`

```haskell
type Operacao = ExceptT ErroAplicacao IO
```

Uma operação é uma sequência de passos em `do`. O primeiro `Left` interrompe os
passos seguintes, sem `if` aninhado e sem exceção:

```haskell
excluirCurso cursoId = emTransacao do
    curso <- noBanco (fetch cursoId)                                  -- exceção do banco → Left
    matriculas <- noBanco (query @Enrollment |> filterWhere (#courseId, cursoId) |> fetch)
    exigir ErroDeExclusao (verificarExclusaoDeCurso semVinculos { matriculasVinculadas = length matriculas })
    noBanco (deleteRecord curso)                                      -- só chega aqui se tudo deu certo
```

| Combinador | Tipo | Para quê |
|---|---|---|
| `exigir` | `(e -> ErroAplicacao) -> Either e a -> Operacao a` | Traz uma regra pura para dentro da operação |
| `garantir` | `ErroAplicacao -> Bool -> Operacao ()` | Interrompe quando a condição é falsa |
| `encontrar` | `Text -> Maybe a -> Operacao a` | `Nothing` vira `NaoEncontrado` |
| `recuperar` | `Operacao a -> (ErroAplicacao -> Operacao a) -> Operacao a` | Caminho alternativo após um erro |
| `protegerCom` | `[Conversor] -> IO a -> Operacao a` | Converte exceções escolhidas em `Left` |
| `noBanco` | `IO a -> Operacao a` | `protegerCom` com as exceções do banco |
| `emTransacao` | `Operacao a -> Operacao a` | Tudo ou nada: um `Left` faz rollback |
| `comResultado` | `Operacao a -> (ErroAplicacao -> IO r) -> (a -> IO r) -> IO r` | Ponto de saída no controller |

`protegerCom` captura só as exceções listadas. O IHP usa exceções internamente para
encerrar a requisição (redirecionar, renderizar), e capturar tudo quebraria esse fluxo.

### Do erro à resposta

```mermaid
sequenceDiagram
    participant C as Controller
    participant O as Operacao
    participant D as Domínio
    participant B as PostgreSQL
    C->>O: comResultado (excluirCurso id)
    O->>B: noBanco (fetch, query)
    B-->>O: registros
    O->>D: exigir (verificarExclusaoDeCurso vinculos)
    D-->>O: Left (PossuiMatriculas "o curso" 3)
    O-->>C: Left (ErroDeExclusao ...)
    C->>C: avisarErro → mensagem em português na tela
```

No controller, `avisarErro` mostra a mensagem do erro ao usuário. `registrarSeInterno`
usa a `gravidadeDoErro`: erros do usuário (validação, regra de negócio) são uso normal e
não vão para o log; falhas internas (banco, cifra) vão para o stderr com o detalhe
técnico, que nunca aparece na tela.

### Três linhas de defesa

1. **Formulário:** `validateField` com as funções de `Validacao` marca o campo inválido.
2. **Domínio:** pipeline de matrícula e regras de exclusão devolvem `Left` com o motivo.
3. **Banco:** `CHECK`, `UNIQUE` e FK recusam o que escapou. `erroDoBanco` reconhece a
   restrição pelo nome e `mensagemDaRestricao` traduz para português.

## Regras que protegem o histórico

- **Troca de matrícula** não altera a matrícula antiga: encerra (`status = encerrada`,
  `closed_at`) e cria uma nova ligada por `replaced_by_id`, numa transação.
- **Notas** só são lançadas, editadas ou excluídas em matrícula ativa (`naMatriculaAtiva`).
- **Exclusões** (Sprint 5): o banco apaga em cascata, então as operações conferem os
  vínculos antes, dentro da mesma transação do `DELETE`:
  - aluno ou curso com matrículas não sai;
  - matrícula encerrada nunca sai; matrícula ativa só sai sem notas;
  - ninguém exclui o próprio usuário, e o último administrador não pode ser excluído.

## Segurança

- Senhas com hash PBKDF2 e sal (IHP), bloqueio da conta após várias tentativas erradas.
- CPF cifrado com AES-256-GCM antes de ir para o banco. Professor vê o CPF mascarado.
- Chave de criptografia obrigatória em produção (`APP_CHAVE_CRIPTOGRAFIA`).
- Permissões por perfil em `Acesso.podeAcessar`, aplicadas no `beforeAction` de cada controller.

## Testes

| Tipo | Onde | Banco | Como rodar |
|---|---|---|---|
| Unitários | `Test/Main.hs`, `Test/Domain/`, `Test/Stress/` | Não | `nix flake check --impure` |
| Integração | `Test/Integration.hs` | Sim, banco próprio `app_teste_integracao` | `nix flake check --impure` |
| Stress | `Stress/` | Sim, o app rodando | `./Stress/rodar.sh` |

Detalhes em [TESTES.md](TESTES.md) e [TESTE-DE-STRESS.md](TESTE-DE-STRESS.md).

## Rotas

| Rota | Login | Perfil |
|---|---|---|
| `GET /Saude` | Não | — (verificação de saúde: `{"status":"ok"}` ou 503) |
| `/`, `/Students`, `/Courses`, `/Enrollments`, `/Grades` | Sim | Professor lê tudo e escreve notas; administrador faz tudo |
| `/Users` | Sim | Só administrador |
