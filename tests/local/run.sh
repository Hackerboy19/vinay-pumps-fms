#!/usr/bin/env bash
# Rebuilds a scratch database from the migrations and runs the smoke test.
# Needs a local PostgreSQL 15+ server and a superuser connection.
#
#   PGUSER=postgres ./tests/local/run.sh
#
# VP_PLATFORM_GRANTS says how the platform hands out rights on new tables:
#   none     (default) nothing by default: Amazon Aurora, plain PostgreSQL,
#            and a Supabase project with automatic exposure switched off
#   classic  everything to anon and authenticated: Supabase's original defaults
# The migrations must end in the same place either way, so CI runs both.
#
# On Supabase itself use `supabase db reset` instead; this script exists so the
# schema can be checked without Docker.
set -euo pipefail

DB="${VP_TEST_DB:-vp_test}"
GRANTS="${VP_PLATFORM_GRANTS:-none}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PSQL="psql -X -q -v ON_ERROR_STOP=1"

$PSQL -d postgres -c "drop database if exists ${DB}" -c "create database ${DB}"

echo "platform grants: $GRANTS"
$PSQL -d "$DB" -v platform_grants="$GRANTS" -f "$ROOT/tests/local/00_auth_stub.sql"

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
