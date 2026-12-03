# ADR 0009: Estratégia de testes em três níveis

- **Status:** Aceita
- **Quando:** Sprint 5

## Contexto

Até a Sprint 4 havia testes unitários, mas duas specs não compilavam mais após mudanças de
assinatura, e o teste de integração só executava `SELECT 1`. Não havia medição de carga.

## Decisão

- **Unitários** (`Test/Main.hs`): domínio puro, mônada `Operacao` (encadeamento,
  recuperação, conversão de exceções) e a estatística do gerador de carga. Sem banco.
- **Integração** (`Test/Integration.hs`): as operações reais contra PostgreSQL. O teste cria
  um banco próprio (`app_teste_integracao`), carrega o `Schema.sql` e esvazia as tabelas antes
  de cada caso. Assim pode rodar com o `devenv up` ligado sem apagar dados de desenvolvimento.
- **Stress** (`Stress/`): `wrk` para vazão e latência, mais um gerador de carga em Haskell
  (`Stress/Carga.hs`) que reprova a rodada acima de 1% de falhas ou 500 ms no p99.
- Os dois primeiros rodam no `nix flake check --impure` e no GitHub Actions.

## Consequências

- Uma spec que para de compilar derruba o CI, em vez de passar despercebida.
- Regras que dependem do banco (transação, restrições) são verificadas de verdade.
- Custo: o teste de integração depende de `psql` no ambiente (o `nix flake check` já fornece).
