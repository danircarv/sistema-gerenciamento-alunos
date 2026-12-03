# ADR 0002: Regra de negócio em funções puras, fora do IHP

- **Status:** Aceita
- **Quando:** Sprints 1 a 4 (registrada retroativamente na Sprint 5)

## Contexto

Média, situação, validação e painel são o coração do sistema e precisam de testes rápidos
e confiáveis. Se ficassem nos controllers, cada teste precisaria de servidor e banco.

## Decisão

Toda regra de negócio fica em `Application/Domain/`, em funções puras sobre tipos próprios
(`Aluno`, `Matricula`, `Avaliacao`). `Conversao.hs` traduz os records gerados pelo IHP para
esses tipos. Os controllers só buscam dados, chamam o domínio e renderizam.

## Consequências

- Os testes unitários rodam sem Postgres, em milissegundos.
- O domínio não muda se o framework mudar.
- Custo: uma camada de conversão entre records do IHP e tipos do domínio.
