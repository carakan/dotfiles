#!/usr/bin/env bash
# Top queries by total execution time. Requires the pg_stat_statements
# extension (add it to shared_preload_libraries, then CREATE EXTENSION).
# Usage: pg_top_queries.sh <dbname> [n]
set -euo pipefail
db="${1:?usage: pg_top_queries.sh <dbname> [n]}"
n="${2:-15}"
if ! psql -d "$db" -tAc "SELECT to_regclass('pg_stat_statements')" 2>/dev/null | grep -q .; then
  echo "pg_stat_statements is not available on '$db'." >&2
  echo "Add 'pg_stat_statements' to shared_preload_libraries, restart PostgreSQL, then:" >&2
  echo "  CREATE EXTENSION pg_stat_statements;" >&2
  exit 1
fi
psql -d "$db" -v n="$n" <<'SQL'
SELECT calls,
       round(total_exec_time::numeric, 1) AS total_ms,
       round(mean_exec_time::numeric, 1)  AS mean_ms,
       "rows" AS rows_returned,
       left(query, 90) AS query
FROM pg_stat_statements
ORDER BY total_exec_time DESC
LIMIT :n;
SQL