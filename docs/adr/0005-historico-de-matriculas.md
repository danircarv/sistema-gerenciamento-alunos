# ADR 0005: Troca de matrícula preserva o histórico

- **Status:** Aceita
- **Quando:** Sprints 1 a 4 (registrada retroativamente na Sprint 5)

## Contexto

Alterar o curso de uma matrícula apagaria a ligação das notas com o curso em que foram
lançadas.

## Decisão

Trocar de matrícula encerra a antiga (`status = encerrada`, `closed_at`) e cria uma nova
ligada por `replaced_by_id`, numa transação. Notas só mudam em matrícula ativa.

## Consequências

- O histórico do aluno fica completo e auditável.
- Matrícula encerrada não conta para o limite por semestre, mas impede repetir curso e semestre.
- Custo: listagens precisam filtrar as ativas (`matriculasAtivas`).
