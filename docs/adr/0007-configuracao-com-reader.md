# ADR 0007: Configuração lida com Reader

- **Status:** Aceita
- **Quando:** Sprints 1 a 4 (registrada retroativamente na Sprint 5)

## Contexto

Notas de corte, tamanho do ranking e limite de matrículas por semestre precisam chegar a
várias funções do painel sem virar parâmetro de cada uma.

## Decisão

Guardar esses valores em `Configuracao` e escrever as funções do painel em
`Reader Configuracao`. O controller roda tudo com `runReader` usando a configuração da aplicação.

## Consequências

- Testes trocam a configuração inteira numa linha (`configuracaoPadrao { notaDeAprovacao = 9 }`).
- Custo: quem não conhece `Reader` precisa entender `asks` e `runReader`.
