#!/usr/bin/env bash
# Teste de stress do sistema. Rode dentro do `devenv shell`, com o app no ar (`devenv up`).
#
#   ./Stress/rodar.sh                          # padrão: 30 s, 50 conexões, 4 threads
#   DURACAO=60s CONEXOES=200 ./Stress/rodar.sh
#   BASE=http://servidor:8000 EMAIL=... SENHA=... ./Stress/rodar.sh
#
# Cada rodada grava a saída completa em Stress/resultados/<data-hora>.txt.
set -euo pipefail

BASE="${BASE:-http://localhost:8000}"
DURACAO="${DURACAO:-30s}"
CONEXOES="${CONEXOES:-50}"
THREADS="${THREADS:-4}"
EMAIL="${EMAIL:-admin@escola.com}"
SENHA="${SENHA:-admin123}"

cd "$(dirname "$0")/.."
command -v wrk >/dev/null || { echo "wrk não encontrado. Entre no devenv shell (o flake.nix já instala o wrk)." >&2; exit 1; }

saida="Stress/resultados/$(date +%Y-%m-%d-%H%M%S).txt"
exec > >(tee "$saida") 2>&1

echo "== Teste de stress em $BASE ($(date -Iseconds))"
echo "   duração $DURACAO, $CONEXOES conexões, $THREADS threads"
echo "   máquina: $(uname -srm), $(nproc) núcleos"

# 1. O app precisa estar no ar e alcançando o banco.
if ! curl -fsS "$BASE/Saude" >/dev/null; then
    echo "O app não respondeu em $BASE/Saude. Suba com 'devenv up' antes." >&2
    exit 1
fi

# 2. Login para medir as páginas protegidas. O cookie de sessão vai para o wrk
#    pela variável STRESS_COOKIE, lida em Stress/relatorio.lua.
jarra="$(mktemp)"
trap 'rm -f "$jarra"' EXIT
curl -fsS -o /dev/null -c "$jarra" --data-urlencode "email=$EMAIL" --data-urlencode "password=$SENHA" "$BASE/CreateSession"
STRESS_COOKIE="$(sed 's/^#HttpOnly_//' "$jarra" | awk '!/^#/ && NF >= 7 { printf "%s=%s; ", $6, $7 }')"
export STRESS_COOKIE

# Sem sessão válida, as páginas protegidas respondem com redirecionamento para o
# login e o wrk contaria isso como sucesso. Por isso a sessão é conferida antes.
status="$(curl -s -o /dev/null -w '%{http_code}' -H "Cookie: $STRESS_COOKIE" "$BASE/Students")"
if [ "$status" != "200" ]; then
    echo "Login falhou ($EMAIL): /Students respondeu $status. Confira EMAIL e SENHA." >&2
    exit 1
fi

# 3. Cenários: da rota mais leve à mais pesada.
#    /Saude        framework + um SELECT 1 (linha de base)
#    /Students     listagem simples com sessão
#    /Enrollments  junta matrículas, alunos, cursos e notas e calcula médias
#    /             painel: carrega tudo e roda filtros, ranking e estatísticas
for rota in /Saude /Students /Enrollments /; do
    echo
    echo "== GET $rota"
    wrk --latency -t"$THREADS" -c"$CONEXOES" -d"$DURACAO" -s Stress/relatorio.lua "$BASE$rota"
done

# 4. A mesma carga pelo gerador em Haskell, que reprova a rodada (código de saída 1)
#    se passar de 1% de falhas ou de 500 ms no p99.
if command -v runghc >/dev/null; then
    segundos="${DURACAO%s}"
    echo
    echo "== Gerador Haskell (Stress/Carga.hs) em /"
    runghc Stress/Carga.hs --url "$BASE/" --cookie "$STRESS_COOKIE" --conexoes "$CONEXOES" --duracao "$segundos"
fi

echo
echo "Saída completa em $saida"
