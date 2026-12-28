---
name: load-testing
description: Measure how much traffic an app survives and find its first bottleneck. Use before a launch, registration opening or demo, after a performance change, or for questions like "how many users can this handle". Covers Locust scripts, target setting, step and spike tests, and reading results. Do not use to profile one slow query (use database-indexes).
---

# Load Testing

Goal: one sentence with numbers. "It handles X requests per second at p95 under Y ms. The first limit is Z."

## Safety gate

Get a clear yes on each before generating load:

- The target is a system the user owns or is authorized to test, and its operators know the time window.
- It is staging, or an agreed production window with a named person who can stop the test.
- Email, payments and paid AI APIs are stubbed or capped. Estimate their cost first.
- Test accounts and data are synthetic.

## Step 1: turn expectations into a target

Ask for expected users, the busiest window and the main journeys. Then calculate:

`requests/s = users in window * requests per user / window in seconds`
`concurrent users = arrivals/s * average session in seconds`

Example: 600 people register within 5 minutes, 8 requests each: 600 * 8 / 300 = 16 requests/s. With 90-second sessions: 2 arrivals/s * 90 = 180 concurrent users.

Test to 2x the target. "1,000 users" is not a target until it has a request rate.

Pass criteria, agreed before the run. Defaults if the user has none: p95 under 500 ms for reads, under 1 s for writes, errors under 1%.

## Step 2: write the scenario

```python
# locustfile.py
import os, random
from locust import HttpUser, LoadTestShape, between, task

class Visitor(HttpUser):
    wait_time = between(2, 8)                 # real users pause

    def on_start(self):
        # Each user needs its own account, or caches and locks look better than they are
        n = random.randint(1, int(os.getenv("TEST_USERS", "1000")))
        self.client.post("/login", json={"email": f"load{n}@example.test",
                                         "password": os.environ["TEST_PASSWORD"]})

    @task(8)
    def browse(self):
        self.client.get("/events")

    @task(3)
    def detail(self):
        # name= groups all IDs into one row in the report
        self.client.get(f"/events/{random.randint(1, 500)}", name="/events/[id]")

    @task(1)
    def register(self):
        with self.client.post("/registrations", json={"event_id": random.randint(1, 500)},
                              catch_response=True) as res:
            if res.status_code == 409:
                res.success()                 # already registered is expected here

class Steps(LoadTestShape):
    # (end second, users, spawn rate). Set the levels from Step 1
    stages = [(180, 45, 5), (360, 90, 5), (540, 180, 10), (720, 360, 20)]

    def tick(self):
        t = self.get_run_time()
        return next(((u, r) for end, u, r in self.stages if t < end), None)
```

```bash
locust -f locustfile.py --headless --host "$STAGING_URL" --csv results --html report.html
```

Replace the weights with real ones from analytics or access logs. Seed the database to the row count expected in a year.

**Locust is a closed model.** Each user waits for a response before sending the next request, so when the app slows down, the load drops and the results look better than reality. Always compare achieved requests/s with the target. If it falls short while latency rises, the system is saturated. For a fixed arrival rate, use k6 with `constant-arrival-rate`.

## Step 3: run in this order

1. **Smoke**: 1 user for 1 minute. Fix script errors first.
2. **Baseline**: 10 users for 3 minutes.
3. **Steps**: 25%, 50%, 100% and 200% of target, 3 minutes or more each. Ignore the first 30 seconds of each.
4. **Spike**: 0 to 100% in 10 seconds with cold caches. Measure recovery time.
5. **Soak**: 60 minutes at 70%, if the app will run unattended. Look for growing memory, connections or queue depth.

Watch the load generator too. Above about 80% CPU on any core, results describe the generator. Add `--processes -1` or more machines.

## Step 4: find the first bottleneck

Take the step where p95 or errors first break the criteria, then see what saturated at that moment:

| Signal at that step | Likely limit | Next skill |
|---|---|---|
| Database CPU high, many rows read | Query cost | database-indexes |
| Database CPU high, same queries repeated | Repeated work | caching |
| App CPU low, requests waiting on the pool | Slow queries, or pool too small | database-indexes, then pool size |
| App CPU high, database idle | App code or instance count | Profile, then horizontal-scaling |
| Workers blocked on external calls | Slow work in the request | background-jobs |
| 429 from a provider | Provider quota | background-jobs, with throttling |
| Nothing saturated, latency rising | Locks, network or generator | Check these before changing the app |

Change one thing, then rerun the identical script and data. Run each configuration at least twice. If two identical runs differ by more than 10%, fix the noise before drawing conclusions.

## Power BI and Fabric

Locust against a report URL measures page loads, not DAX or capacity use. Replay the report's queries with distinct filter values, and watch the Capacity Metrics app. Test on a separate capacity: load on a shared one can throttle other teams' reports.

## Done when

- [ ] Target met at 100% with the agreed criteria, and the 200% result is known
- [ ] First bottleneck named with a metric as evidence
- [ ] Spike tested with cold caches
- [ ] Script, seed data and results stored in the repository

## Report back

| Step | Users | Target req/s | Achieved req/s | p50 | p95 | p99 | Errors | Saturated resource |
|---|---|---|---|---|---|---|---|---|

Follow with the capacity sentence and one recommended fix, not a list of ten.
