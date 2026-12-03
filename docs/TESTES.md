# Testes

Três níveis, do mais rápido ao mais realista. A decisão está em
[ADR 0009](adr/0009-estrategia-de-testes.md).

```bash
nix flake check --impure     # unitários + integração + build (o mesmo que o CI roda)
./Stress/rodar.sh            # teste de stress, com o app no ar (devenv up)
```

## Unitários — `Test/Main.hs`

Sem banco e sem servidor. Rodam em milissegundos.

| Spec | O que cobre |
|---|---|
| `MediaSpec` | Média simples e ponderada, arredondamento escolar, situação, calculadora com currying |
| `ValidacaoSpec` | Nota, peso, nome, e-mail, RA, semestre, avaliação, mensagens |
| `AcessoSpec` | Permissões por perfil e recurso |
| `RelatorioSpec` | Estatísticas em uma passada, taxa de aprovação, resumo por curso |
| `CpfSpec`, `CriptografiaSpec` | Dígitos verificadores, máscara, cifra e detecção de adulteração |
| `ConfiguracaoSpec` | Classificação lida por `Reader` |
| `ColecoesSpec` | `Functor` e `Foldable` de `PorSituacao` |
| `SemestresSpec` | Lista infinita de semestres consumida com `take` |
| `PipelineMatriculaSpec` | Etapas em CPS, ordem das validações, matrícula encerrada |
| `PainelSpec` | Filtros, desempenho por aluno, ranking, contagem por situação |
| `ExclusaoSpec` | Quando aluno, curso, matrícula e usuário podem ser excluídos; mensagens |
| `ErrosSpec` | Reconhecimento da restrição violada, gravidade, mensagens |
| `OperacaoSpec` | A mônada de erros: curto-circuito, `exigir`, `garantir`, `encontrar`, `recuperar`, conversão de exceções e exceções que **não** podem ser engolidas |
| `Stress/EstatisticaSpec` | Percentis, resumo da rodada, critério de aprovação do teste de stress |

## Integração — `Test/Integration.hs`

Executa as operações reais (`Application/Operacoes.hs`) contra PostgreSQL:

- restrições do banco (`CHECK`, `UNIQUE`) voltam como `Left (RestricaoDoBanco ...)`;
- registro inexistente volta como `NaoEncontrado`, sem exceção;
- matrícula: normalização do semestre, duplicidade, limite por semestre;
- troca de matrícula: encerra a antiga, liga à nova, mantém as notas;
- `emTransacao`: um `Left` ou uma restrição violada no meio desfaz o que já foi gravado;
- notas não entram em matrícula encerrada;
- exclusões protegidas (curso, aluno, matrícula, usuário).

O `nix flake check` sobe um Postgres vazio e define `DATABASE_URL`. O teste cria nesse
servidor o banco `app_teste_integracao`, carrega `Application/Schema.sql` e esvazia as
tabelas antes de cada caso. Por usar um banco próprio, também pode ser rodado localmente
com o `devenv up` ligado, sem tocar nos dados de desenvolvimento.

## Stress — `Stress/`

Ver [TESTE-DE-STRESS.md](TESTE-DE-STRESS.md).
