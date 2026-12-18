---
name: perfsql
description: PostgreSQL performance engineering for Rails applications — EXPLAIN/query analysis, indexing strategy, vacuum & bloat, partitioning, connection pooling (PgBouncer), replication, and monitoring. Use when tuning slow queries, designing or auditing indexes, diagnosing bloat/locks/replication lag, choosing data types, or provisioning a throwaway PostgreSQL test database. Distilled from "High Performance PostgreSQL for Rails" (Andrew Atkinson, Pragmatic Bookshelf).
metadata:
  origin: local
---

# perfSQL — PostgreSQL Performance for Rails

A field guide for making PostgreSQL (and Rails-on-PostgreSQL) fast. Pair it with
the executable helpers in `commands/` (this skill) and the runnable sample/test
harness at `~/Downloads/high-performance-postgresql-for-rails/sql-samples/`.

## When to use

- A query, endpoint, or background job is slow and you need to find out **why**.
- Deciding what index to add — or whether an existing index is used at all.
- Table/index bloat, autovacuum not keeping up, transaction-ID wraparound risk.
- Large or time-series tables that should be partitioned.
- Connection storms / `max_connections` exhaustion → pooling.
- Replication lag, read scaling, failover.
- Standing up a throwaway database to test a performance change safely.

It is **strategy + measurement workflow**, not a substitute for the PostgreSQL
docs on version-specific syntax.

## Golden rule: measure before you change anything

Never tune from a guess. Get the real plan and the real timings:

```sql
EXPLAIN (ANALYZE, BUFFERS, SETTINGS, WAL) <query>;
```

- `ANALYZE` executes it; `BUFFERS` shows physical/logical reads; `SETTINGS`
  surfaces non-default planner settings; `WAL` shows write volume.
- Read `Rows Removed by Filter`, `Seq Scan` on large tables, `Rows Removed by
  Join Filter`, and buffer counts — not just the top-level execution time.
- Aggregate hot spots come from `pg_stat_statements`; production plans from
  `auto_explain`. See `commands/pg_top_queries.sh`.

Change **one** thing, re-measure, and compare against the baseline.

## Indexing — decision guide

| Situation | Use |
|---|---|
| Equality + range (`WHERE a = ? AND b > ?`) | Composite B-tree `(a, b)` — equality columns first |
| Index-only scan for a payload column | Covering index `CREATE INDEX … (k) INCLUDE (payload)` (PG 11+) |
| Rarely-true predicate (`WHERE deleted_at IS NULL`) | Partial index `CREATE INDEX … WHERE deleted_at IS NULL` |
| Time-series append column (`created_at`) | BRIN on that column — tiny, cache-friendly |
| Geo / full-text / range overlap | GiST / SP-GiST / GIN |
| Lookup on an expression (`LOWER(email)`) | Expression index `CREATE INDEX … (LOWER(email))` |
| Enforce uniqueness | Unique index / unique constraint |

Rules:

- **Every index costs writes.** Audit and drop unused ones —
  `commands/pg_index_usage.sh` reports `idx_scan = 0`.
- Build on a live table with `CREATE INDEX CONCURRENTLY` (cannot run inside a
  transaction; on failure it leaves an `INVALID` index — drop and retry).
- Composite order: equality columns first, then the range/sort column.
- A covering index can turn heap fetches into an index-only scan — verify with
  `BUFFERS` that heap fetches actually dropped before trusting it.

## Vacuum, bloat, and autovacuum

- Bloat = dead tuples plus pages vacuum has not reclaimed. Watch `n_dead_tup`
  and the dead-tuple ratio (`commands/pg_bloat.sh`).
- Tune autovacuum per hot table:
  `ALTER TABLE t SET (autovacuum_vacuum_scale_factor = 0.02, autovacuum_analyze_scale_factor = 0.01, fillfactor = 90);`
  Lower scale factor + threshold = vacuum more often.
- `fillfactor < 100` leaves free space on each page so **HOT updates** (updates
  that do not touch indexed columns) can reuse the same page → less bloat and
  cheaper writes. Keep indexed columns stable.
- Index bloat → `REINDEX (CONCURRENTLY)`. Table bloat autovacuum cannot fix →
  `pg_repack` (online, lock-light).
- Wraparound: monitor `age(relfrozenxid)`; autovacuum must keep up or the DB
  shuts down to protect itself.

## Partitioning

- Declarative `RANGE` (time), `LIST` (region/tenant), `HASH` (even spread).
- Wins: **partition pruning** (scan only relevant partitions), fast bulk drops
  (`DROP PARTITION` instead of a huge `DELETE`), per-partition maintenance.
- A partitioned table needs a **composite primary key that includes the
  partition key** — e.g. `PRIMARY KEY (id, created_at)` for `RANGE (created_at)`.
- Manage partitions with **pgslice** (Rails-friendly) plus `pg_cron` to
  pre-create future months. See `sql-samples/sh/pgslice_*` and the
  `trip_positions` partition samples.
- Do **not** partition prematurely — a few million rows usually do not need it;
  indexes and the planner handle that. Partition for scale, pruning, and drops.

## Data types and schema

- Smallest type that fits: `SMALLINT`/`INTEGER` over `BIGINT` unless needed;
  `TEXT` over `VARCHAR(n)` (no penalty in PostgreSQL, drops a constraint).
- `jsonb` over `json` (indexable, decomposed) — but do not jsonb-ify hot filter
  columns; real columns with indexes beat JSON extraction for frequent predicates.
- Domains / enums for controlled vocabularies (e.g. `vehicle_statuses`).
- `citext` for case-insensitive comparison, or a unique index on `LOWER(col)`.
- Avoid over-normalizing when reads dominate; denormalize deliberately with
  covering indexes or materialized views.

## Connection pooling (PgBouncer)

- App servers open many connections; `max_connections` is not free — context
  switching collapses throughput. Put **PgBouncer** in front.
- **Transaction pooling** is the safe default for pooled apps, but it breaks
  session-level features: `SET`, advisory locks, and **prepared statements**
  (tune `query_executed`/`statement_cache_size`, or use session pooling).
- Right-size the pool; watch for **idle in transaction** sessions that hold
  locks and bloat (`commands/pg_connections.sh`).

## Replication and read scaling

- Streaming replication (primary → hot standby) gives HA and read scaling.
- Async = fast writes, small lag, possible lost commits on failover; sync =
  durable, slower writes. Choose per workload.
- Monitor lag via `pg_stat_replication` (`sent_lsn` vs `replay_lsn`) —
  `commands/pg_replication_lag.sh`.
- Route read-only traffic to replicas (Rails `database.yml` read replicas), but
  expect replication lag → stale reads on the standby.
- Build a standby with `pg_basebackup` + recovery config; `pg_ctl promote` to
  fail over.

## Monitoring and observability

- `pg_stat_statements` — aggregate query timings (top offenders).
- `auto_explain` — log slow plans in production.
- `pg_stat_activity` — what is running / blocked right now.
- `pg_stat_user_tables` / `pg_stat_user_indexes` — seq scans, index usage, dead tuples.
- `pgBadger` — turn PostgreSQL logs into reports.
- Reset stats (`pg_stat_statements_reset()`) after a baseline change so new
  numbers reflect the new reality.

## Safe DDL in Rails (constraints and indexes)

- `add_index …, algorithm: :concurrently` → `CREATE INDEX CONCURRENTLY`
  (requires `disable_ddl_transaction!` in the migration).
- Add a foreign key without a long lock: `ADD CONSTRAINT … NOT VALID`, then
  `VALIDATE CONSTRAINT` (validates existing rows without blocking writes).
- `DROP INDEX CONCURRENTLY` / `DROP CONSTRAINT CONCURRENTLY`.
- Backfill in **batches**, not one giant UPDATE, to avoid lock and replication
  blowups — use an intermediate table plus batched updates (see the book's
  backfill samples).

## Bulk data operations

- `COPY` / `\COPY` is the fastest bulk load — orders of magnitude over
  row-by-row INSERT.
- Generate synthetic/test data with `generate_series` (see `dummy_data.sql`).
- Rails: `insert_all` / `upsert_all` for batch writes; avoid N+1 inserts.
- Set `statement_timeout`, run large loads in a transaction, and
  `VACUUM ANALYZE` afterward so the planner has fresh statistics.

## Custom commands (this skill)

Executable helpers in `commands/`. Run `commands/<name>.sh <dbname> [args]`
(they use `psql` from `PATH`; set `PGDATABASE`/`PG*` env vars or pass the db).

| Command | Purpose |
|---|---|
| `pg_explain.sh <db> "<query>"` | `EXPLAIN (ANALYZE, BUFFERS, SETTINGS, WAL)` |
| `pg_index_usage.sh <db>` | Unused indexes + seq-scan-heavy tables |
| `pg_bloat.sh <db>` | Dead-tuple ratio + last autovacuum per table |
| `pg_locks.sh <db>` | Blocked sessions and who is blocking them |
| `pg_top_queries.sh <db> [n]` | Top queries by total time (`pg_stat_statements`) |
| `pg_connections.sh <db>` | Connections by state / application / client |
| `pg_autovacuum.sh <db>` | Autovacuum settings + last run per table |
| `pg_table_sizes.sh <db>` | Relation sizes (table / index / toast) |
| `pg_replication_lag.sh <db>` | Replication lag from `pg_stat_replication` |
| `pg_test_db.sh <newdb> [rows] [dummy.sql]` | Create + load a test database |

## Test harness

A ready PostgreSQL test database lives at
`~/Downloads/high-performance-postgresql-for-rails/sql-samples/`:

- `dummy_data.sql` creates the `rideshare` app schema **and** a 10,000,000-row
  `temp.users` performance table (override the row count with
  `-v user_count=N`). Requires PostgreSQL 16+.
- `sql/` holds 190 runnable samples from the book; `ruby/`, `sh/`, `docker/`,
  `yml/` hold the supporting migrations, scripts, and configs.
- Spin one up with `commands/pg_test_db.sh <newdb> 1000000` (smaller) or
  `psql -d <db> -f dummy_data.sql`, then reproduce and tune against it.

## Quick diagnostic workflow

1. `commands/pg_top_queries.sh <db>` → find the expensive query.
2. `commands/pg_explain.sh <db> "…"` → get the real plan; look for Seq Scans on
   big tables, `Rows Removed by Filter`, and buffer counts.
3. Pick the fix (index / rewrite / partition / type) from the guides above.
4. Apply with `CONCURRENTLY` / `NOT VALID` where lock time matters.
5. Re-run step 2 and compare; check `pg_index_usage.sh` and `pg_bloat.sh` for
   side effects (unused indexes, new bloat).