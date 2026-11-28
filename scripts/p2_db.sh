#!/usr/bin/env bash
# Project 2 practice database: a scratch copy of the Part 3 database (db "proj2")
# on the local PostgreSQL, so you can try your new SQL without touching the app's data.
# Usage: scripts/p2_db.sh reset | apply [file] | psql
#   reset  : drop "proj2" and re-copy it from the local Part 3 database "proj1part2"
#   apply  : run a SQL file in proj2 (default db/project2.sql); stops at the first error
#   psql   : open psql on proj2
set -euo pipefail
cd "$(dirname "$0")/.."
export LC_ALL=en_US.UTF-8
PGBIN="${PGBIN:-$(ls -d /opt/homebrew/opt/postgresql@*/bin /usr/local/opt/postgresql@*/bin 2>/dev/null | head -1 || true)}"
export PATH="$PGBIN:$PATH"
H="-h 127.0.0.1 -p 55440 -U dev"
case "${1:-}" in
  reset)
    psql $H -d postgres -qc "DROP DATABASE IF EXISTS proj2" -c "CREATE DATABASE proj2 OWNER dev"
    pg_dump $H -d proj1part2 --no-owner | psql $H -d proj2 -q -v ON_ERROR_STOP=1 >/dev/null
    echo "proj2 = fresh copy of the Part 3 database." ;;
  apply) psql $H -d proj2 -v ON_ERROR_STOP=1 -f "${2:-db/project2.sql}" ;;
  psql)  psql $H -d proj2 ;;
  *) echo "usage: $0 reset|apply [file]|psql"; exit 1 ;;
esac
