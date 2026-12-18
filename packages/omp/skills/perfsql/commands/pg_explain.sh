#!/usr/bin/env bash
# EXPLAIN (ANALYZE, BUFFERS, SETTINGS, WAL) a query. NOTE: ANALYZE executes it.
# Usage: pg_explain.sh <dbname> "<SQL query>"
set -euo pipefail
db="${1:?usage: pg_explain.sh <dbname> \"<query>\"}"
q="${2:?usage: pg_explain.sh <dbname> \"<query>\"}"
exec psql -d "$db" -x -c "EXPLAIN (ANALYZE, BUFFERS, VERBOSE, SETTINGS, WAL) $q"