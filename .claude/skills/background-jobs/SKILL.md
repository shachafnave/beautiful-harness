---
name: background-jobs
description: Move slow, flaky or rate-limited work out of a web request into a queue with workers. Use for document parsing, OCR, AI generation, embeddings, email, exports, imports, request timeouts, duplicate sends, stuck jobs, and retry or dead-letter design. Also use before building a job table in Fabric Warehouse. Do not use for a slow read query (use database-indexes or caching).
---

# Background Jobs

Goal: the request returns immediately, the work survives crashes, and running a job twice does no harm.

## Gate: does this belong in a queue?

Yes if any of these hold: p95 over 1 second, calls an external or rate-limited API, must survive a restart, or needs retries.
No if the user needs the result to continue and it is reliably fast. A queue then adds polling for nothing.

## Step 1: choose the queue

| You have | Use |
|---|---|
| Postgres, up to hundreds of jobs per second | Job table with `FOR UPDATE SKIP LOCKED` (below) |
| Redis already, some loss tolerable | Redis-backed library. Check its persistence and acknowledgement settings |
| A cloud platform | Its managed queue, such as Azure Service Bus or SQS |
| Only Fabric Warehouse | Not a warehouse table, see below |

**Fabric Warehouse is not a queue.** Write conflicts are evaluated per table, not per row, so two workers updating different jobs can still conflict and one rolls back (errors 24556, 24706). `PRIMARY KEY` and `UNIQUE` exist only as `NOT ENFORCED`, so they cannot block duplicates. Keep job state in an OLTP store such as SQL database in Fabric, Azure SQL or Postgres, and write only results to the warehouse.

## Step 2: request handler

In this order:

1. Validate the input and the user's permission.
2. Store the large input in a file or object store.
3. Insert the job with an idempotency key and only the input's ID.
4. Return `202` with the job ID.

Insert the job in the same transaction as the business row it belongs to. With an external queue, use an outbox table. Otherwise a crash between the two writes loses the job or creates an orphan.

## Step 3: job table and claim (Postgres 13+)

```sql
CREATE TABLE jobs (
  id              bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  kind            text        NOT NULL,
  idempotency_key text        NOT NULL,
  payload         jsonb       NOT NULL,
  status          text        NOT NULL DEFAULT 'queued'
                  CHECK (status IN ('queued','running','succeeded','dead')),
  attempts        int         NOT NULL DEFAULT 0,
  max_attempts    int         NOT NULL DEFAULT 5,
  run_at          timestamptz NOT NULL DEFAULT now(),
  lease_until     timestamptz,
  lease_token     uuid,
  last_error      text,
  created_at      timestamptz NOT NULL DEFAULT now(),
  finished_at     timestamptz,
  UNIQUE (kind, idempotency_key)
);
CREATE INDEX jobs_queued_idx  ON jobs (run_at)      WHERE status = 'queued';
CREATE INDEX jobs_running_idx ON jobs (lease_until) WHERE status = 'running';
```

Enqueue. No row returned means the job already exists, so look it up and return its ID:

```sql
INSERT INTO jobs (kind, idempotency_key, payload) VALUES ($1, $2, $3)
ON CONFLICT (kind, idempotency_key) DO NOTHING RETURNING id;
```

Claim one job, then commit before doing the work:

```sql
UPDATE jobs SET status = 'running', attempts = attempts + 1,
       lease_until = now() + interval '5 minutes', lease_token = gen_random_uuid()
WHERE id = (
  SELECT id FROM jobs WHERE status = 'queued' AND run_at <= now()
  ORDER BY run_at FOR UPDATE SKIP LOCKED LIMIT 1)
RETURNING id, kind, payload, attempts, max_attempts, lease_token;
```

Finish. Zero rows updated means the lease was lost to another worker, so discard this result:

```sql
UPDATE jobs SET status = 'succeeded', finished_at = now(), lease_until = NULL
WHERE id = $1 AND lease_token = $2 AND status = 'running';
```

Fail with a retryable error (`$3` = delay in seconds, `$4` = error). For a permanent error, set `status = 'dead'` directly:

```sql
UPDATE jobs SET
  status      = CASE WHEN attempts >= max_attempts THEN 'dead' ELSE 'queued' END,
  run_at      = now() + make_interval(secs => $3),
  finished_at = CASE WHEN attempts >= max_attempts THEN now() END,
  last_error  = $4, lease_until = NULL
WHERE id = $1 AND lease_token = $2 AND status = 'running';
```

Recover crashed workers, every minute. The attempt limit applies here too, otherwise a job that kills its worker loops forever:

```sql
UPDATE jobs SET
  status      = CASE WHEN attempts >= max_attempts THEN 'dead' ELSE 'queued' END,
  finished_at = CASE WHEN attempts >= max_attempts THEN now() END,
  last_error  = 'lease expired', lease_until = NULL
WHERE status = 'running' AND lease_until < now();
```

Set the lease above the job timeout, or extend it from the worker while a long job runs.

## Step 4: make side effects safe to repeat

Delivery is at least once. Exactly once is not available across a database and an external service, so choose per effect:

| Side effect | Technique |
|---|---|
| Database write | Upsert on a natural key, in the same transaction as the finish update |
| API with idempotency keys | Send `kind:idempotency_key` as the key on every attempt |
| Email with no idempotency support | Choose: mark before sending (a crash can lose one) or after (a crash can duplicate one). Ask the user which is worse |
| Paid AI call | Store the output under an input hash and check it before calling |

## Step 5: classify errors

| Error | Action |
|---|---|
| Timeout, connection reset, 5xx | Retry after `random(0, min(300, 2^attempt * 2))` seconds |
| 429 | Retry after the `Retry-After` value, and reduce worker concurrency |
| Other 4xx, corrupt file, unsupported type | Dead immediately, with a message the user can act on |
| Unknown exception | Retry up to the limit, then dead |

Give every external call its own timeout, shorter than the job timeout.

## Done when

- [ ] Handler p95 under 300 ms
- [ ] `kill -9` on a worker mid-job: the job finishes after the lease expires, with one visible effect
- [ ] Same idempotency key submitted twice: one job
- [ ] A corrupt input goes to dead on the first attempt, and the user sees why
- [ ] Alerts on oldest queued job age, dead count and queue depth
- [ ] Someone can replay a dead job without editing the database by hand

## Report back

State: queue chosen and why, idempotency key per job kind, retry policy, side-effect choice for each effect, and which failure tests ran.
