# Teste de stress

Mede quantas requisições por segundo o sistema atende e com que latência, da rota mais
leve à mais pesada, e reprova a rodada se passar dos limites.

## Ferramentas

| Arquivo | O que faz |
|---|---|
| `Stress/rodar.sh` | Roteiro completo: confere o app, faz login, roda o `wrk` em cada rota e depois o gerador Haskell. Grava a saída em `Stress/resultados/`. |
| `Stress/relatorio.lua` | Script do `wrk`: envia o cookie de sessão e imprime uma linha `RESUMO` com vazão, falhas e percentis. |
| `Stress/Carga.hs` | Gerador de carga em Haskell: N threads leves do GHC repetem GETs por um tempo fixo, medem cada latência e calculam p50/p90/p99. Sai com código 1 se a rodada for reprovada. |
| `Stress/Estatistica.hs` | Parte pura do gerador (percentis, resumo, critério). Tem testes unitários. |

O `wrk`, o `curl` e as bibliotecas do gerador (`http-client`, `async`) vêm do `flake.nix`.

## Como rodar

```bash
devenv up                    # terminal 1: app em http://localhost:8000
./Stress/rodar.sh            # terminal 2, dentro da pasta do projeto
```

Variáveis opcionais:

| Variável | Padrão | Significado |
|---|---|---|
| `BASE` | `http://localhost:8000` | Endereço do app |
| `DURACAO` | `30s` | Duração de cada cenário |
| `CONEXOES` | `50` | Conexões simultâneas |
| `THREADS` | `4` | Threads do `wrk` |
| `EMAIL`, `SENHA` | administrador de teste | Usuário para as páginas protegidas |

Exemplos:

```bash
DURACAO=60s CONEXOES=200 ./Stress/rodar.sh

# Só o gerador Haskell, com limites próprios (5% de falhas, p99 até 800 ms):
runghc Stress/Carga.hs --url http://localhost:8000/Saude --conexoes 100 --duracao 20 --max-falhas 5 --max-p99 800
```

## Cenários

| Rota | O que exercita |
|---|---|
| `GET /Saude` | Linha de base: framework + um `SELECT 1`, sem sessão |
| `GET /Students` | Listagem simples com sessão e checagem de permissão |
| `GET /Enrollments` | Junta matrículas, alunos, cursos e notas e calcula a média de cada matrícula |
| `GET /` | Painel: carrega tudo, aplica filtros, ranking e estatísticas |

O roteiro faz login antes e confere que `/Students` responde 200. Sem isso, as páginas
protegidas redirecionariam para o login e o `wrk` contaria o redirecionamento como sucesso.

## Critério de aprovação

O gerador Haskell reprova a rodada (código de saída 1) se:

- mais de **1%** das requisições falhar (status 4xx/5xx ou erro de conexão), ou
- o **p99** da latência passar de **500 ms**.

Os dois limites mudam com `--max-falhas` e `--max-p99`.

## Resultados

Preencha com a saída de `Stress/rodar.sh` (linhas `RESUMO`). Anote a máquina e a
quantidade de dados no banco, porque o painel e a lista de matrículas ficam mais lentos
conforme o banco cresce.

**Ambiente:** _máquina, núcleos, memória · banco com N alunos, M matrículas, K notas · build de desenvolvimento ou produção_

| Rota | Conexões | Req/s | Falhas | p50 | p90 | p99 |
|---|---|---|---|---|---|---|
| `/Saude` | 50 | | | | | |
| `/Students` | 50 | | | | | |
| `/Enrollments` | 50 | | | | | |
| `/` | 50 | | | | | |

### Como ler

- A diferença entre `/Saude` e as outras rotas mostra o custo da sessão, das consultas e
  da renderização HSX.
- O painel (`/`) e `/Enrollments` carregam as tabelas inteiras e cruzam os registros em
  memória (`montarMatriculas`, compreensões de lista). Se forem os mais lentos e piorarem
  com o tamanho do banco, o próximo passo é filtrar no SQL e paginar.
- Rode o servidor de desenvolvimento e o de produção separadamente: o de desenvolvimento
  recompila e recarrega código e é bem mais lento. Para números de produção, use o
  binário gerado pelo `nix build`.
