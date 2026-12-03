# ADR 0001: Haskell, IHP e PostgreSQL

- **Status:** Aceita
- **Quando:** Sprints 1 a 4 (registrada retroativamente na Sprint 5)

## Contexto

A disciplina pede programação funcional aplicada a um sistema web completo, com banco
relacional e ambiente reprodutível para uma equipe que usa Windows, Linux e macOS.

## Decisão

Usar Haskell com o framework IHP 1.6 e PostgreSQL. O ambiente inteiro (GHC, bibliotecas,
Postgres) é declarado no `flake.nix` e travado no `flake.lock`; o `devenv up` sobe banco e
servidor juntos. No Windows, roda no WSL.

## Consequências

- Rotas, records e consultas são tipados: um campo renomeado no schema quebra a compilação,
  não a produção.
- Todos recebem as mesmas versões, sem instalação manual.
- Custo: o primeiro build sem o cache do IHP leva horas, e o Postgres não roda como root
  (documentado no README).
