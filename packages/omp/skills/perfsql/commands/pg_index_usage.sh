#!/usr/bin/env bash
# Unused indexes (idx_scan = 0, excluding constraint-backed) and tables with
# heavy sequential scans (index candidates).
# Usage: pg_index_usage.sh <dbname>
set -euo pipefail
db="${1:?usage: pg_index_usage.sh <dbname>}"
psql -d "$db" <<'SQL'
\echo == Indexes never used (excludes PK/UNIQUE/FK-backed), largest first ==
SELECT s.schemaname, s.relname AS table_name, s.indexrelname AS index_name,
       pg_size_pretty(pg_relation_size(s.indexrelid)) AS index_size
FROM pg_stat_user_indexes s
WHERE s.idx_scan = 0
  AND NOT EXISTS (SELECT 1 FROM pg_constraint con WHERE con.conindid = s.indexrelid)
ORDER BY pg_relation_size(s.indexrelid) DESC;

\echo == Tables with heavy sequential scans (consider an index) ==
SELECT schemaname, relname, seq_scan, seq_tup_read, idx_scan,
       pg_size_pretty(pg_relation_size(relid)) AS size
FROM pg_stat_user_tables
WHERE seq_tup_read > 10000 AND seq_scan > 100
ORDER BY seq_tup_read DESC
LIMIT 20;
SQL