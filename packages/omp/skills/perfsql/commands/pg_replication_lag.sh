#!/usr/bin/env bash
# Replication lag from the primary's pg_stat_replication (run on PRIMARY).
# Usage: pg_replication_lag.sh <dbname>
set -euo pipefail
db="${1:?usage: pg_replication_lag.sh <dbname>}"
psql -d "$db" <<'SQL'
\echo == Standby replication lag (run on the PRIMARY) ==
SELECT application_name, client_addr, state, sync_state,
       pg_size_pretty(pg_wal_lsn_diff(sent_lsn, replay_lsn)) AS replay_lag,
       write_lag, flush_lag, replay_lag
FROM pg_stat_replication;
SQL