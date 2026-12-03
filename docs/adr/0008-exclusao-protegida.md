# ADR 0008: Exclusão protegida contra perda de histórico

- **Status:** Aceita
- **Quando:** Sprint 5

## Contexto

As chaves estrangeiras apagam em cascata: excluir um curso apagava todas as matrículas e
notas da turma, sem aviso. Excluir a única conta de administrador deixava o sistema sem
ninguém capaz de gerir usuários. E as exclusões não tratavam erro do banco (página 500).

## Decisão

Regras puras em `Application/Domain/Exclusao.hs`, aplicadas por `excluirAluno`,
`excluirCurso`, `excluirMatricula` e `excluirUsuario` em `Operacoes.hs`:
- aluno ou curso com matrículas não sai;
- matrícula encerrada nunca sai; matrícula ativa só sai sem notas;
- ninguém exclui o próprio usuário; o último administrador não sai.

A contagem dos vínculos e o `DELETE` rodam na mesma transação.

## Consequências

- Mudança de comportamento: antes era possível excluir um curso com alunos. Agora é preciso
  excluir as matrículas antes, e a mensagem diz quantas são.
- O `ON DELETE CASCADE` continua no banco; a regra fica na aplicação, onde pode explicar o motivo.
- As regras têm testes unitários (`ExclusaoSpec`) e de integração.
