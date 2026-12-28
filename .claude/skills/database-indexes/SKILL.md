---
name: database-indexes
description: Diagnose and fix slow database queries with evidence from the query plan. Use for slow list pages, slow dashboards, full table scans, missing or unused indexes, N+1 queries, slow pagination, EXPLAIN output, and slow Fabric Warehouse queries, where clustering replaces indexes. Do not use when the query is already fast but runs too often (use caching).
---

# Database Indexes

Goal: the query reads close to the number of rows it returns, proven by a plan before and after.

## Step 0: identify the engine

The fix depends on it, so ask or check before suggesting any DDL.

| Engine | Tool |
|---|---|
| Postgres | B-tree, partial and covering indexes (Steps 1 to 4) |
| Azure SQL, SQL Server, SQL database in Fabric | Same design rules, T-SQL syntax: `INCLUDE`, filtered indexes, Query Store |
| Fabric Warehouse | No user-managed indexes. Use `CLUSTER BY`, data types and statistics (see below) |
| Lakehouse Delta tables | `ZORDER BY` or liquid clustering |
| Power BI import model | Not an index problem. Reduce columns and cardinality, and fix the DAX |

## Step 1: find the query worth fixing (Postgres)

```sql
SELECT queryid, calls, round(total_exec_time) AS total_ms,
       round(mean_exec_time::numeric, 1) AS mean_ms,
       shared_blks_hit + shared_blks_read AS blocks, left(query, 120) AS query
FROM pg_stat_statements ORDER BY total_exec_time DESC LIMIT 10;
```

Rank by total time. High calls with a low mean usually means N+1: fix the code, not the index.

## Step 2: read the plan

```sql
EXPLAIN (ANALYZE, BUFFERS) SELECT ...;
```

`ANALYZE` executes the statement. For writes, wrap it in `BEGIN; ... ROLLBACK;`. Use real parameter values and production-like row counts.

| Plan shows | Meaning | Action |
|---|---|---|
| Seq Scan with a large `Rows Removed by Filter` | No usable index | Add one (Step 3) |
| Seq Scan returning much of the table | Scan is the right plan | Return fewer rows, or aggregate |
| Index Scan plus Sort on many rows | Index lacks the sort column | Add the `ORDER BY` column to it |
| Estimated and actual rows differ 10x or more | Bad statistics | `ANALYZE table`, then extended statistics |
| Nested Loop with a high `loops` count | Inner side runs repeatedly | Index the inner join column |
| Index exists but is not used | Function or type cast on the column | Expression index, or fix the type |

## Step 3: design the index

Column order: equality columns, then the sort column, then other range columns.

```sql
-- WHERE user_id = $1 ORDER BY created_at DESC, id DESC LIMIT 10
CREATE INDEX CONCURRENTLY uploads_user_recent_idx
  ON uploads (user_id, created_at DESC, id DESC);
```

- Extend an existing index before adding one. `(a, b)` makes a separate non-unique `(a)` redundant in most cases.
- Partial: `WHERE status = 'pending'` when the query always has that filter and it matches few rows.
- Covering: `INCLUDE (title)` to avoid table reads. Confirm `Index Only Scan` with low `Heap Fetches`.
- Case-insensitive search needs an expression index on `lower(email)`. `LIKE '%text%'` needs `pg_trgm`, not a B-tree.
- Postgres does not index foreign key columns automatically. Check them for joins and parent deletes.
- Postgres 18 can skip-scan an index whose leading column is not filtered. Treat it as a bonus when that column has few distinct values, not as a design basis.

`CREATE INDEX CONCURRENTLY` cannot run inside a transaction, so turn off the migration tool's transaction for that step. If it fails, it leaves an invalid index. Drop it and retry:

```sql
SELECT indexrelid::regclass FROM pg_index WHERE NOT indisvalid;
```

## Step 4: fix the query shape

- Select only the needed columns.
- Use keyset pagination for deep lists. `OFFSET 100000` still reads 100,000 rows:

```sql
SELECT id, title, created_at FROM uploads
WHERE user_id = $1 AND (created_at, id) < ($2, $3)
ORDER BY created_at DESC, id DESC LIMIT 10;
```

- Replace N+1 with a join or `WHERE id = ANY($1)`.
- Use half-open date ranges, `>= start AND < end`, never a function on the column.

## Fabric Warehouse

Find candidates in `queryinsights.long_running_queries` and `queryinsights.frequently_run_queries`, then compare runs:

```sql
SELECT submit_time, total_elapsed_time_ms, allocated_cpu_time_ms,
       data_scanned_remote_storage_mb, result_cache_hit, command
FROM queryinsights.exec_requests_history
ORDER BY submit_time DESC;
```

Nonzero `data_scanned_remote_storage_mb` means a cold run. Compare cold with cold, and disable the result cache while testing with `OPTION (USE HINT ('DISABLE_RESULT_SET_CACHE'))`.

Clustering is the closest thing to an index. It was in preview when this was written, so check its status before production use:

```sql
CREATE TABLE dbo.Shipments_Clustered
WITH (CLUSTER BY (ShipDate, CustomerID))
AS SELECT * FROM dbo.Shipments;
```

- One to four columns, chosen from frequent `WHERE` filters with mid to high cardinality. Their order does not matter, unlike a B-tree.
- Good for large tables with selective filters. It does not help equality joins, and it slows ingestion.
- It cannot be added to an existing table. Rebuild with `CREATE TABLE AS SELECT`, then recheck permissions, constraints and dependent views before swapping names.
- `PRIMARY KEY` and `UNIQUE` are `NOT ENFORCED`. Test for duplicates in the load.
- Match data types on both sides of joins, size `varchar(n)` realistically, and avoid `varchar(max)`.
- Update statistics after large loads, so the first report query does not pay for it.

## Done when

- [ ] Before and after plans captured with the same parameters and data volume
- [ ] Rows or blocks read are close to rows returned. In Fabric, scanned MB dropped on cold runs
- [ ] Insert and update time on the table checked after the change
- [ ] Change shipped as a migration, with a rollback statement
- [ ] After a representative period, `pg_stat_user_indexes.idx_scan` shows use. Check replicas before dropping anything

## Report back

| Query | Plan before | Plan after | Blocks or MB before | After | ms before | ms after |
|---|---|---|---|---|---|---|
