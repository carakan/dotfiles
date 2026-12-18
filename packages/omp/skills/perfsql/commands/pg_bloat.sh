#!/usr/bin/env bash
# Dead-tuple ratio and last autovacuum/autoanalyze per table (bloat signal).
# Usage: pg_bloat.sh <dbname>
set -euo pipefail
db="${1:?usage: pg_bloat.sh <dbname>}"
psql -d "$db" <<'SQL'
SELECT schemaname, relname,
       n_live_tup, n_dead_tup,
       round(100.0 * n_dead_tup / NULLIF(n_live_tup + n_dead_tup, 0), 1) AS dead_pct,
       last_autovacuum, last_autoanalyze, autovacuum_count
FROM pg_stat_user_tables
ORDER BY n_dead_tup DESC
LIMIT 25;
SQL