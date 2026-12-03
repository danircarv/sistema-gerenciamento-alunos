# ADR 0003: Erros como valores: Either e a mônada Operacao

- **Status:** Aceita
- **Quando:** Sprints 1 a 4, ampliada na Sprint 5

## Contexto

O IHP sinaliza falhas do banco com exceções. Sem tratamento, uma violação de `UNIQUE` ou um
banco fora do ar vira página 500, e o usuário perde o que digitou. Ao mesmo tempo, o IHP usa
exceções para encerrar a requisição (redirecionar, renderizar), então não dá para capturar tudo.

## Decisão

- Regras puras devolvem `Either ErroEspecifico a`.
- Operações com IO usam `type Operacao = ExceptT ErroAplicacao IO` (`Application/Domain/Operacao.hs`).
- `protegerCom` converte em `Left` só as exceções listadas; `noBanco` lista as do banco
  (`HasqlError`, `HasqlSessionError`, `RecordNotFoundException`).
- `emTransacao` faz rollback quando a operação termina em `Left`.
- Os controllers saem da mônada por `comResultado`, com uma continuação para cada caso.
- Na Sprint 5 isso passou a valer para todas as escritas: cursos, usuários e todas as exclusões.

## Consequências

- Nenhum erro previsível chega ao usuário como 500; cada um tem mensagem em português.
- O tipo da função mostra que ela pode falhar e com quais erros.
- `gravidadeDoErro` separa erro do usuário de falha interna; só a segunda vai para o log.
- Custo: o código precisa envolver cada acesso ao banco com `noBanco`.
