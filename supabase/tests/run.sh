#!/usr/bin/env bash
# Apply the migrations to a throwaway local Postgres (with pgvector) and run the RLS tests.
# Usage: supabase/tests/run.sh   (needs postgres 15+ binaries and pgvector on PATH)
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
bin="${PG_BIN:-$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | sort -V | tail -1)}"
tmp="$(mktemp -d)"
data="$tmp/data"
trap 'run "$bin/pg_ctl" -D "$data" stop -m immediate >/dev/null 2>&1 || true; rm -rf "$tmp"' EXIT
run() { if [ "$(id -u)" = 0 ]; then runuser -u postgres -- "$@"; else "$@"; fi; }
chmod 777 "$tmp"
run "$bin/initdb" -D "$data" -A trust -U postgres >/dev/null
run "$bin/pg_ctl" -D "$data" -o "-p 54329 -k $tmp -c listen_addresses=''" -l "$tmp/log" start -w >/dev/null
psql=(psql -h "$tmp" -p 54329 -U postgres -q -v ON_ERROR_STOP=1 -d postgres)
"${psql[@]}" -f "$here/bootstrap.sql"
for f in "$here"/../migrations/*.sql; do "${psql[@]}" -f "$f"; done
"${psql[@]}" -f "$here/rls_test.sql"
