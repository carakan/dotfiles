#!/usr/bin/env bash
# Create a test database and load the book's dummy_data.sql harness.
# Usage: pg_test_db.sh <newdbname> [user_count] [dummy_data.sql]
set -euo pipefail
db="${1:?usage: pg_test_db.sh <newdbname> [user_count] [dummy_data.sql]}"
rows="${2:-10000000}"
sql="${3:-$HOME/Downloads/high-performance-postgresql-for-rails/sql-samples/dummy_data.sql}"
[[ -f "$sql" ]] || { echo "dummy_data.sql not found at: $sql (pass it as arg 3)" >&2; exit 1; }
createdb "$db"
echo "loading $sql into '$db' (user_count=$rows) ..."
psql -d "$db" -v user_count="$rows" -v ON_ERROR_STOP=1 -f "$sql"
echo "done. connect with: psql -d $db"