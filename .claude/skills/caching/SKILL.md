---
name: caching
description: Add or fix a shared cache for an expensive result that many users request. Use for slow dashboards, leaderboards, repeated aggregations, repeated AI calls, stale-data bugs, low hit rates, cache stampedes, and Fabric Warehouse result set caching. Do not use when one uncached query is slow for a single user (use database-indexes) or when the work is a one-off slow task (use background-jobs).
---

# Caching

Goal: compute an expensive shared result once per freshness window, and stay correct when the cache is empty, stale or down.

## Gate: answer these before writing code

| Question | Go | Stop |
|---|---|---|
| Expected hit rate = 1 - (distinct keys per TTL / requests per TTL) | 0.8 or higher | Under 0.5: the key is too specific, caching will not help |
| Staleness budget, in one sentence | "May be up to 60 s old" | Nobody can state it, or it must be exact (payments, stock at checkout, permissions) |
| Is the uncached query already reasonable? | Yes | No: fix the query first, or every miss still hurts |
| Who may see the result? | Everyone with the same key | Not known: do not cache |

If the user has not given a staleness budget, ask for it. It is a business decision, not a default to invent.

## Step 1: build the key

`{app}:{resource}:v{schema}:{tenant}:{permission_scope}:{hash of sorted params}`

- Include everything that changes the output: tenant, role or row-level-security scope, locale, filters, page.
- Normalize parameters before hashing (sort, trim, apply defaults), otherwise equal requests miss.
- Bump `v{schema}` whenever the cached shape changes. Old and new code run side by side during a deploy.
- For AI output, hash the input, model name, prompt version and parameters. Leaving out the prompt version serves old answers after a prompt change.

## Step 2: choose invalidation

| Situation | Use |
|---|---|
| Budget of seconds to minutes | TTL only. Simplest, default choice |
| Users must see their own write | Delete the key after the commit, plus TTL as backstop |
| Data changes on a schedule | Put the refresh ID or data version in the key |
| One write affects many keys | Version number per group, incremented on write |

Delete after the database commit, never before: a reader could re-cache the old value. Even then, a slow reader that started before the commit can write an old value back, so the TTL is what bounds staleness. Set it no higher than the budget.

## Step 3: implement

Python with redis-py. A soft TTL marks a value stale. A hard TTL removes it. One caller refreshes while others get the stale value.

```python
import json, random, time, uuid
import redis

_UNLOCK = "if redis.call('get',KEYS[1])==ARGV[1] then return redis.call('del',KEYS[1]) end return 0"

def get_or_compute(r, key, compute, soft_ttl=45, grace=15, lock_ttl=30, wait=2.0):
    """Max age served is about soft_ttl * 1.1 + grace. Keep that within the staleness budget."""
    try:
        raw = r.get(key)
    except redis.RedisError:
        return compute()                       # cache down: slower, still correct
    entry = json.loads(raw) if raw else None
    if entry and time.time() < entry["fresh_until"]:
        return entry["value"]

    lock, token = f"{key}:lock", uuid.uuid4().hex
    try:
        got_lock = r.set(lock, token, nx=True, ex=lock_ttl)
    except redis.RedisError:
        return entry["value"] if entry else compute()
    if not got_lock:
        if entry:
            return entry["value"]              # stale but inside the grace window
        deadline = time.time() + wait
        while time.time() < deadline:          # cold miss: wait for the lock holder
            time.sleep(0.05)
            try:
                raw = r.get(key)
            except redis.RedisError:
                break
            if raw:
                return json.loads(raw)["value"]
        return compute()

    try:
        started = time.time()                  # age counts from before the read
        value = compute()
        soft = soft_ttl * random.uniform(0.9, 1.1)   # jitter: keys do not expire together
        ttl = int(started + soft + grace - time.time())
        if ttl > 0:
            try:
                r.set(key, json.dumps({"value": value, "fresh_until": started + soft}), ex=ttl)
            except redis.RedisError:
                pass
        return value
    finally:
        try:
            r.eval(_UNLOCK, 1, lock, token)    # release only our own lock
        except redis.RedisError:
            pass
```

- Create the client with short timeouts, for example `redis.Redis(socket_timeout=0.2, socket_connect_timeout=0.2)`. Without them, a hung Redis hangs the app.
- Set `lock_ttl` above the p99 compute time.
- Configure `maxmemory` with an eviction policy. The default, `noeviction`, makes writes fail when memory is full.
- When Redis is down, every request hits the database. Confirm the database survives that, or limit concurrent recomputes.

## Fabric Warehouse and SQL analytics endpoint

Check the built-in cache before adding Redis. Result set caching is on by default, and any change to a referenced table invalidates it.

```sql
SELECT TOP 50 submit_time, result_cache_hit, total_elapsed_time_ms,
       data_scanned_remote_storage_mb, command
FROM queryinsights.exec_requests_history
ORDER BY submit_time DESC;
-- result_cache_hit: 2 = hit, 1 = this run created the cache, 0 = not applicable
```

If a repeated query stays at 0, check for these documented blockers:

- No referenced table has at least 100,000 rows
- Estimated result over 10,000 rows
- `GETDATE()`, `CURRENT_USER` or another runtime constant. Pass a literal date instead
- `CAST` or `CONVERT` involving `date`
- Window aggregates
- Row-level security or dynamic data masking
- Cross-database query, explicit transaction or temp table

Do not remove row-level security to get cache hits.

## Done when

- [ ] Hit rate measured under real or simulated traffic, and compared with the gate estimate
- [ ] 100 concurrent requests on a cold key trigger 1 compute, not 100
- [ ] Redis stopped in staging: responses are slower but correct
- [ ] Two users with different permissions never share a key (automated test)
- [ ] A source change appears within the staleness budget

## Report back

State: key format, staleness budget, TTLs, invalidation rule, hit rate, and p95 latency before and after.
