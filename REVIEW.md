# Review instructions

Failure in this repo means <<WORST_FAILURE>>. That is always Important.

- A claim about behavior needs a file and a line as evidence.
- If a bug is part of a pattern, say so, so every case gets fixed.
- When the hooks in `.claude/hooks/` change, check that `tests/hooks.test.sh`
  covers the new path, because a hook that exits 1 instead of 2 silently lets
  the turn end.
- Skip lockfiles, generated code, vendored skills listed in `skills-lock.json`,
  and anything `scripts/check.sh` already checks.
- Style and naming are a Nit. Report five of those at most.
