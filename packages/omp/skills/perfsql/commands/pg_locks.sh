#!/usr/bin/env bash
# Blocked sessions + their blockers, and long idle-in-transaction sessions.
# Usage: pg_locks.sh <dbname>
set -euo pipefail
db="${1:?usage: pg_locks.sh <dbname>}"
psql -d "$db" <<'SQL'
\echo == Sessions waiting on a lock (blocked_by_pids = blockers) ==
SELECT a.pid, a.usename, a.application_name, a.state,
       a.wait_event_type, a.wait_event,
       pg_blocking_pids(a.pid) AS blocked_by_pids,
       left(a.query, 60) AS query
FROM pg_stat_activity a
WHERE cardinality(pg_blocking_pids(a.pid)) > 0
ORDER BY a.query_start;

\echo == Idle in transaction longer than 60s ==
SELECT pid, usename, now() - state_change AS idle_for, left(query, 60) AS last_query
FROM pg_stat_activity
WHERE state = 'idle in transaction'
  AND now() - state_change > interval '60 seconds'
ORDER BY state_change;
SQL