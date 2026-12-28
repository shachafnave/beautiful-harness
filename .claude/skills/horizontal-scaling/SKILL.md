---
name: horizontal-scaling
description: Prepare an app to run as several instances behind a load balancer, and decide whether it should. Use when one instance is saturated, when uptime must survive an instance failure, or for lost sessions, duplicate scheduled jobs, too many database connections, failed requests during deploys, health checks and autoscaling limits. Do not use before a load test has shown that the app tier is the limit, unless the goal is availability.
---

# Horizontal Scaling

Goal: any instance can serve any request, any instance can die, and the database survives the maximum instance count.

## Gate: is this the right fix?

| Evidence | Decision |
|---|---|
| Load test shows app CPU or memory saturated, database has headroom | Go |
| Uptime target cannot tolerate one instance failing | Go, minimum 2 instances, even at low traffic |
| Database is the saturated resource | Stop. More instances make it worse. Use database-indexes or caching |
| Requests wait on external calls | Stop. Use background-jobs |
| No load test | Stop. Use load-testing first |
| A larger instance solves it and brief downtime is acceptable | Take the larger instance |

## Step 1: find local state

Search the code and classify every hit:

```bash
grep -rnE "lru_cache|@cache\b|setInterval|node-cron|APScheduler|BackgroundScheduler|MemoryStore|InMemory" src/
grep -rnE "open\([^)]*['\"][wa]b?['\"]|writeFile|/tmp/|multer|SaveAs" src/
grep -rnE "^[A-Za-z_]+ *= *(\{\}|\[\]|dict\(|set\()" --include='*.py' src/
```

| Found | Symptom with 2 instances | Move to |
|---|---|---|
| In-memory sessions | Random logouts | Shared store, or signed tokens with a revocation plan |
| Uploads on local disk | File missing about half the time | Object storage |
| In-process cache | Different answers on refresh | Redis, or accept it with a short TTL |
| Timers and cron in the web process | Job runs once per instance | Platform scheduler, or the lock below |
| In-memory rate limits | Limit multiplied by instance count | Shared counter |
| WebSocket connections | Messages reach only some users | Pub/sub backplane |
| Migrations at startup | Instances race on the schema | A separate deploy step |

Scheduled job guard in Postgres. A unique row per run works even if the instances' timers drift, which a short lock does not:

```sql
CREATE TABLE scheduled_runs (job text, run_for timestamptz, PRIMARY KEY (job, run_for));

-- run_for is the scheduled time, not now(). Run the job only if a row is returned
INSERT INTO scheduled_runs VALUES ('daily-report', $1) ON CONFLICT DO NOTHING RETURNING job;
```

Use it to enqueue a job in the same transaction (see background-jobs), so that a crash does not lose the run. Fabric Warehouse cannot do this, because its keys are not enforced.

## Step 2: calculate the connection budget

`max instances * processes per instance * (pool size + overflow) + workers + admin reserve <= max connections`

Example: 6 instances * 4 processes * (5 + 5) = 240. Postgres defaults to `max_connections = 100`, so this fails at peak, not in testing. Lower the pool size, or add PgBouncer. Its transaction mode breaks session features such as session advisory locks and `LISTEN`.

Count a rolling deploy too: old and new instances overlap.

## Step 3: health checks and shutdown

- **Liveness**: the process responds. Never check the database here, or a database outage restarts every instance.
- **Readiness**: this instance can serve. Check that startup finished. Be careful with shared dependencies: if all instances fail together, the balancer has nowhere to send traffic.

Shutdown order on `SIGTERM`:

1. Fail readiness.
2. Keep serving for a few seconds while the balancer notices.
3. Stop accepting connections and finish active requests.
4. Close pools and exit, before the platform's kill timeout.

Set timeouts from outside in, with each layer longer than the one it calls: balancer 60 s, app 30 s, database statement 10 s. Set the app's keep-alive timeout longer than the balancer's idle timeout, or occasional 502s appear. Retry at one layer only, and only idempotent requests.

## Step 4: prove it with two instances

Turn off sticky sessions and rerun the load test script with the same data. Compare throughput at the same p95.

| Gain from 1 to 2 instances | Meaning |
|---|---|
| 1.7x or more | The app tier was the limit. Continue |
| 1.2x to 1.7x | A shared resource is close to its limit. Find it before adding a third |
| Under 1.2x | The limit is elsewhere. Go back to load-testing Step 4 |

## Step 5: autoscale with limits

- **Minimum**: 2 for availability, ideally in separate zones.
- **Maximum**: the lower of the connection budget and the cost limit. Never leave it open.
- **Signal**: the metric that saturated first. CPU at 60% is a reasonable start. For I/O-bound apps, use concurrent requests, and for workers, oldest job age.
- **Speed**: scale out fast, scale in slowly.
- **Known spikes**: scale ahead on a schedule. Autoscaling reacts minutes after registration opens.

## Platform choice

Use the simplest platform the organization already runs. An instance-count setting on a managed service (Azure Container Apps, App Service, ECS) is enough for most teams. Choose Kubernetes only if a team already operates it. In a regulated or air-gapped environment, confirm approved services with the platform owner before designing.

## Done when

- [ ] Every local-state hit is moved or explicitly accepted
- [ ] Connection budget holds at maximum instances during a deploy
- [ ] Killing one instance under load: errors stay within the agreed budget, and capacity recovers
- [ ] Deploy under load: zero failed requests
- [ ] Each scheduled job runs once per schedule with 2 or more instances
- [ ] Alert fires when the instance count reaches the maximum

## Report back

State: evidence for scaling, state moved, the connection calculation, measured gain from 1 to 2 instances, and minimum and maximum with the reason for each.
