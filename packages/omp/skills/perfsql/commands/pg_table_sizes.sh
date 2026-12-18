#!/usr/bin/env bash
# Relation sizes: heap only vs indexes+toast vs total.
# Usage: pg_table_sizes.sh <dbname>
set -euo pipefail
db="${1:?usage: pg_table_sizes.sh <dbname>}"
psql -d "$db" <<'SQL'
SELECT schemaname, relname,
       pg_size_pretty(pg_relation_size(relid))                                AS heap_only,
       pg_size_pretty(pg_total_relation_size(relid) - pg_relation_size(relid)) AS idx_toast,
       pg_size_pretty(pg_total_relation_size(relid))                          AS total
FROM pg_stat_user_tables
ORDER BY pg_total_relation_size(relid) DESC
LIMIT 25;
SQL