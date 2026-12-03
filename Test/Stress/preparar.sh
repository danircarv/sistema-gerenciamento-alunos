#!/usr/bin/env bash
# Cria (ou recria) o banco do teste de estresse, separado do banco de desenvolvimento.
# Uso, dentro do ambiente do projeto (direnv): Test/Stress/preparar.sh [alunos] [cursos]
set -euo pipefail
cd "$(dirname "$0")/../.."

BANCO=app_stress
ALUNOS=${1:-2000}
CURSOS=${2:-40}
URL_STRESS="${DATABASE_URL/\/app\?//$BANCO?}"

psql "$DATABASE_URL" -q -c "DROP DATABASE IF EXISTS $BANCO WITH (FORCE)" -c "CREATE DATABASE $BANCO"
psql "$URL_STRESS" -q -v ON_ERROR_STOP=1 -c 'CREATE EXTENSION IF NOT EXISTS "uuid-ossp"' -f Application/Schema.sql -f Application/Fixtures.sql
psql "$URL_STRESS" -v ON_ERROR_STOP=1 -v alunos="$ALUNOS" -v cursos="$CURSOS" -v por_aluno=4 -v notas=4 -f Test/Stress/seed.sql
echo "$URL_STRESS"
