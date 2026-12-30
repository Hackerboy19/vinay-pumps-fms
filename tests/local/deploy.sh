#!/usr/bin/env bash
# Tests scripts/migrate.mjs, the script that loads the database during a
# Vercel build, against a local PostgreSQL server.
#
#   1. It builds an empty database with nothing but that script, the way a
#      plain server such as Amazon Aurora is built: platform file, then the
#      migrations. The smoke and separation tests must pass on the result.
#   2. A second run changes nothing.
#   3. It refuses when a file that was already applied has been edited.
#   4. It refuses a database that already holds somebody else's tables, and
#      writes nothing to it.
#
#   PGUSER=postgres ./tests/local/deploy.sh
#
# Needs Node.js with the project's packages installed (npm ci).
set -euo pipefail

DB="${VP_TEST_DB:-vp_test}_deploy"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PSQL="psql -X -q -v ON_ERROR_STOP=1"

# The address is built from the same settings psql uses. A password, if any,
# comes from PGPASSWORD, which the driver reads by itself.
if [ -n "${PGHOST:-}" ]; then
  address() { echo "postgres://${PGUSER:-postgres}@${PGHOST}:${PGPORT:-5432}/$1"; }
else
  address() { echo "postgres:///$1?host=/var/run/postgresql"; }
fi
migrate() { (cd "$ROOT" && MIGRATE=1 DATABASE_URL="$(address "$1")" node scripts/migrate.mjs); }

$PSQL -d postgres -c "drop database if exists ${DB}" -c "create database ${DB}"

echo "--- 1. build an empty database with the deploy script"
migrate "$DB"
out=$($PSQL -d "$DB" -f "$ROOT/tests/local/smoke.sql")
echo "$out" | grep -q "smoke test passed" || { echo "the smoke test did not pass on the built database" >&2; exit 1; }
echo "smoke and separation tests passed on the database the deploy script built"

echo "--- 2. a second run changes nothing"
out=$(migrate "$DB")
echo "$out"
echo "$out" | grep -q "already up to date" || { echo "the second run was not a no-op" >&2; exit 1; }

echo "--- 3. an applied file that was edited is refused"
copy=$(mktemp -d)
cp "$ROOT"/supabase/migrations/*.sql "$copy"/
first=$(ls "$copy" | head -n 1)
echo "-- edited after it was applied" >> "$copy/$first"
if out=$(cd "$ROOT" && MIGRATE=1 MIGRATIONS_DIR="$copy" DATABASE_URL="$(address "$DB")" node scripts/migrate.mjs 2>&1); then
  echo "an edited migration was accepted" >&2; exit 1
fi
echo "$out" | grep -q "was changed after it was applied" || { echo "$out" >&2; exit 1; }
echo "refused, as it should be"
rm -rf "$copy"

echo "--- 4. a database with somebody else's tables is refused and left alone"
$PSQL -d postgres -c "drop database if exists ${DB}_other" -c "create database ${DB}_other"
$PSQL -d "${DB}_other" -c "create table public.users (id serial primary key, email text)"
if out=$(migrate "${DB}_other" 2>&1); then
  echo "a foreign database was accepted" >&2; exit 1
fi
echo "$out" | grep -q "left untouched" || { echo "$out" >&2; exit 1; }
left=$($PSQL -At -d "${DB}_other" -c "select (select count(*) from pg_namespace where nspname in ('auth','app','supabase_migrations')) || ' schemas, ' || (select count(*) from pg_tables where schemaname = 'public') || ' table'")
[ "$left" = "0 schemas, 1 table" ] || { echo "the foreign database was changed: $left" >&2; exit 1; }
echo "refused, and nothing was written to it"

$PSQL -d postgres -c "drop database if exists ${DB}" -c "drop database if exists ${DB}_other"
echo "deploy test passed"
