#!/usr/bin/env bash
# Sobe o build de produção otimizado (-O1, RTS -A96m -N) na porta 8090, usando o banco do estresse.
# O pacote .#default do IHP é compilado sem otimização (-O0) e roda num núcleo só.
# Uso, dentro do ambiente do projeto (direnv): Test/Stress/servidor.sh
set -euo pipefail
cd "$(dirname "$0")/../.."

APP=$(nix build .#optimized-prod-server --impure --no-link --print-out-paths | tail -1)
export DATABASE_URL="${DATABASE_URL/\/app\?//app_stress?}"
export PORT=8090
export IHP_ENV=Production
export IHP_BASEURL="http://localhost:$PORT"
export APP_CHAVE_CRIPTOGRAFIA="${APP_CHAVE_CRIPTOGRAFIA:-$(head -c 32 /dev/urandom | base64)}"
exec "$APP/bin/RunProdServer" > /tmp/estresse-servidor.log 2>&1
