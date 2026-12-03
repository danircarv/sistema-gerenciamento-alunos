# ADR 0004: Restrições no banco como última linha de defesa

- **Status:** Aceita
- **Quando:** Sprints 1 a 4 (registrada retroativamente na Sprint 5)

## Contexto

A validação do formulário pode ser contornada (requisição montada à mão, duas abas, condição
de corrida entre a checagem e o `INSERT`).

## Decisão

Repetir no `Schema.sql` as regras essenciais como `CHECK`, `UNIQUE`, `ENUM` e chaves
estrangeiras, com nomes previsíveis. `erroDoBanco` reconhece a restrição violada pelo nome e
`mensagemDaRestricao` traduz para português.

## Consequências

- O dado inválido nunca é gravado, mesmo que a aplicação tenha um defeito.
- O usuário vê "Este RA já está cadastrado", e não o texto do Postgres.
- Custo: ao criar uma restrição nova, é preciso acrescentar a tradução em `Erros.hs`
  (sem ela, aparece uma mensagem genérica com o nome da restrição).
