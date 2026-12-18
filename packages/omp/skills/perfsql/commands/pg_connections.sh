#!/usr/bin/env bash
# Connection counts by state / application / client, plus max_connections.
# Usage: pg_connections.sh <dbname>
set -euo pipefail
db="${1:?usage: pg_connections.sh <dbname>}"
psql -d "$db" <<'SQL'
\echo == By state ==
SELECT state, count(*) FROM pg_stat_activity GROUP BY state ORDER BY count DESC;
\echo == By application_name ==
SELECT coalesce(application_name, '(none)') AS app, count(*)
FROM pg_stat_activity GROUP BY application_name ORDER BY count DESC;
\echo == By client_addr ==
SELECT coalesce(host(client_addr)::text, '(local)') AS client, count(*)
FROM pg_stat_activity GROUP BY client_addr ORDER BY count DESC;
\echo == max_connections ==
SHOW max_connections;
SQL