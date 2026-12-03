# ADR 0006: CPF cifrado com AES-256-GCM

- **Status:** Aceita
- **Quando:** Sprints 1 a 4 (registrada retroativamente na Sprint 5)

## Contexto

CPF é dado pessoal sensível. Um vazamento do banco não deve expor os CPFs.

## Decisão

Cifrar o CPF com AES-256-GCM (biblioteca `crypton`) antes de gravar. O nonce aleatório é gerado
em IO e passado à função pura `cifrarComNonce`. A chave vem de `APP_CHAVE_CRIPTOGRAFIA` em
produção; sem ela o app não sobe.

## Consequências

- O GCM detecta texto adulterado ou chave errada (`decifrar` devolve `Nothing`).
- Professor vê o CPF mascarado; só administrador vê completo.
- Custo: trocar a chave torna ilegíveis os CPFs já gravados.
