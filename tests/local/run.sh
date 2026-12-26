#!/usr/bin/env bash
# Rebuilds a scratch database from the migrations and runs the smoke test.
# Needs a local PostgreSQL 15+ server and a superuser connection.
#
#   PGUSER=postgres ./tests/local/run.sh
#
# On Supabase itself use `supabase db reset` instead; this script exists so the
# schema can be checked without Docker.
set -euo pipefail

DB="${VP_TEST_DB:-vp_test}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PSQL="psql -X -q -v ON_ERROR_STOP=1"

$PSQL -d postgres -c "drop database if exists ${DB}" -c "create database ${DB}"

$PSQL -d "$DB" -f "$ROOT/tests/local/00_auth_stub.sql"

for f in "$ROOT"/supabase/migrations/*.sql; do
  echo "migrate: $(basename "$f")"
  $PSQL -d "$DB" -o /dev/null -f "$f"
done

echo "seed"
$PSQL -d "$DB" -f "$ROOT/supabase/seed.sql"

if [ -f "$ROOT/tests/local/smoke.sql" ]; then
  echo "smoke test"
  $PSQL -d "$DB" -f "$ROOT/tests/local/smoke.sql"
fi

echo "OK"
