#!/usr/bin/env bash
# Per-table autovacuum storage settings + last vacuum/analyze activity.
# Usage: pg_autovacuum.sh <dbname>
set -euo pipefail
db="${1:?usage: pg_autovacuum.sh <dbname>}"
psql -d "$db" <<'SQL'
SELECT s.schemaname, c.relname,
       c.reloptions AS table_settings,
       s.last_autovacuum, s.last_autoanalyze,
       s.autovacuum_count, s.autoanalyze_count,
       s.n_dead_tup
FROM pg_stat_user_tables s
JOIN pg_class c ON c.oid = s.relid
ORDER BY s.n_dead_tup DESC
LIMIT 25;
SQL