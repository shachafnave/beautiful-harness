# Routines

Recurring maintenance that runs on a schedule without being asked. Each
routine is written as an outcome brief: what done looks like, where the
evidence is, how broad it is, how often it runs, and the check that proves it
worked. Leave the steps to the agent.

Every routine works on its own branch and opens a pull request. A routine
never merges, never pushes to the default branch, and never deletes anything
outside its pull request. The hooks and deny rules apply to a scheduled run
exactly as they do to a session, and a run with no one watching takes no step
that needs a human yes; it stops and says so in the pull request.

Scheduling lives outside the repo (a scheduled task in Claude, `/schedule`, or
CI). This file is the source of truth for what each routine is asked to do.
Start with one routine, read its first few pull requests, and add the next
only once the first earns trust.

## Active routines

| Routine | Cadence | Scheduled in | Started |
| --- | --- | --- | --- |
| <<ROUTINE>> | <<CADENCE>> | <<WHERE>> | <<DATE>> |

## Briefs

### Dead code sweep

- **Outcome:** a pull request that removes code nothing uses anymore, with the
  build, lint, and tests from `AGENTS.md` passing.
- **Evidence:** the import graph, the codebase map, and a search for each
  candidate's name, including dynamic and string references.
- **Scope:** one pull request per run, at most <<MAX_FILES>> files. Skip
  anything exported for outside callers or named in `docs/PRODUCT.md`.
- **Cadence:** weekly, Monday 9:00.
- **Done when:** checks pass, the codebase map drops the deleted rows, and the
  pull request lists each removal with the evidence that it was unused.

### Flaky test repair

- **Outcome:** every test that failed and then passed on the same commit in the
  last week has its root cause fixed, not a retry added.
- **Evidence:** the CI run history.
- **Scope:** all flaky tests found that week. Skipping, deleting, or
  quarantining a test is not a fix.
- **Cadence:** weekly.
- **Done when:** each fixed test passes <<REPEAT_RUNS>> runs in a row locally,
  and the pull request names the cause for each.

### Docs drift

- **Outcome:** `docs/codebase-map.md`, the Commands table in `AGENTS.md`, and
  the README match the code.
- **Evidence:** the file tree and the commands themselves, run once each.
- **Scope:** documentation only.
- **Cadence:** weekly.
- **Done when:** the checks from `AGENTS.md` pass and every changed row is
  backed by a file that exists or a command that was run.

### Performance target

- **Outcome:** the target in `docs/PRODUCT.md` is met, or the pull request
  explains what blocks it.
- **Evidence:** a profile of the path, before and after the change.
- **Scope:** one target per routine.
- **Cadence:** weekly.
- **Done when:** the pull request shows the before and after measurement from
  the same method, and checks pass.
