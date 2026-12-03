# Sprint 5 — onde está cada requisito

## 21. Tratamento de erros monádico robusto

| Onde | O que mostrar |
|---|---|
| `Application/Domain/Operacao.hs` | `type Operacao = ExceptT ErroAplicacao IO` e os combinadores `exigir`, `garantir`, `encontrar`, `recuperar`, `protegerCom`, `comResultado` |
| `Application/Domain/Erros.hs` | `ErroAplicacao` (soma de todos os erros), `Gravidade` e `gravidadeDoErro`, tradução das restrições do banco |
| `Application/Domain/Exclusao.hs` | Regras puras de exclusão com `Either ErroExclusao ()` |
| `Application/Operacoes.hs` | `noBanco`, `emTransacao` (rollback em `Left`), `excluirAluno/Curso/Matricula/Usuario` |
| `Web/Controller/Prelude.hs` | `avisarErro` e `registrarSeInterno`: mensagem na tela, detalhe técnico só no log |
| `Web/Controller/*.hs` | Todas as gravações e exclusões passam por `comResultado` |

**O que dizer**
- Erro é valor, não exceção: o tipo `Operacao a` avisa que a função pode falhar.
- No `do`, o primeiro `Left` interrompe o resto — é o `>>=` do `ExceptT`.
- `protegerCom` só captura as exceções listadas, porque o IHP usa exceções para redirecionar.
- `emTransacao` junta as duas coisas: se a operação termina em `Left`, a transação é desfeita.
- Antes, excluir um curso apagava em cascata as matrículas e notas sem aviso; agora a
  regra recusa e diz quantas matrículas prendem o curso.

**Se perguntarem:** por que não `MonadError`/`mtl`? → `ExceptT` sobre `IO` basta para um único
tipo de erro, deixa os tipos concretos e mais fáceis de ler, e os combinadores são funções
comuns. Por que não capturar `SomeException`? → engoliria as exceções que o IHP usa para
responder a requisição.

## 22. Testes unitários + de integração

| Onde | O que mostrar |
|---|---|
| `Test/Main.hs` | 14 specs, sem banco |
| `Test/Domain/OperacaoSpec.hs` | Testes da própria mônada: curto-circuito (com `IORef` provando que o passo seguinte não rodou), recuperação, conversão de exceções e a exceção que **não** pode ser engolida |
| `Test/Domain/ExclusaoSpec.hs`, `ErrosSpec.hs` | Regras e mensagens novas |
| `Test/Integration.hs` | Operações reais contra PostgreSQL: restrições, transação com rollback, troca de matrícula, exclusões |

**O que dizer**
- Duas specs antigas não compilavam mais (assinaturas mudaram) e os arquivos de teste
  começavam com comentários `/* */` e `//`, que não existem em Haskell. Foram corrigidos.
- O teste de integração cria um banco próprio, então não apaga os dados de desenvolvimento.
- Tudo roda no `nix flake check --impure` e no GitHub Actions.

## 23. Teste de stress

| Onde | O que mostrar |
|---|---|
| `Stress/rodar.sh` | Roteiro: confere o app, faz login, `wrk` em 4 rotas, depois o gerador Haskell |
| `Stress/Carga.hs` | Gerador de carga em Haskell com `async` (threads leves) e `http-client` |
| `Stress/Estatistica.hs` | Percentis e critério de aprovação, em funções puras e testadas |
| `GET /Saude` | Rota de saúde sem login, usada como linha de base |
| `docs/TESTE-DE-STRESS.md` | Cenários, critério e tabela de resultados |

## 24. Documentação de arquitetura e decisões

- `docs/ARQUITETURA.md` — camadas, módulos, fluxo do erro até a tela, segurança, testes.
- `docs/adr/` — 9 decisões no formato contexto / decisão / consequências.

## 25. Código limpo e tipado

- Erros com tipos próprios por camada (`ErroValidacao`, `ErroMatricula`, `ErroExclusao`)
  reunidos em `ErroAplicacao`; nenhuma função devolve `Text` como erro.
- Gerador de carga com `Resultado`, `Medicao`, `Resumo` e `Limites` em vez de números soltos.
- Regras de negócio novas são funções puras; o IO fica nas bordas.
- `-Wall` sem avisos nos módulos novos.

## 26. Apresentação + app completa

- Apresentação da Sprint 5: deck de slides (exportado para `docs/apresentacao-sprint-5.pdf`). O slide de resultados do stress é preenchido com uma rodada real de `./Stress/rodar.sh`.
- App completa: CRUD de alunos, cursos, matrículas, notas e usuários; painel; login por
  perfil; CPF cifrado; verificação de saúde; exclusão protegida.
