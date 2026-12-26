# Decision criteria and routines plan

**Goal:** Give the agent the written criteria it needs for judgment calls (a threat model and product principles), a place to keep recurring maintenance briefs, and a list of assignments to retry on newer models.

**Source:** A curated summary of Boris Cherny's twelve Claude Code workflows for 2027 (tips 5, 6, 8, 10 and 12). The summary is secondary; nothing here depends on an exact quote.

## Files touched

| File | Change |
| --- | --- |
| `docs/threat-model.md` | New. Threat model template: assets, actors, risks in scope, risks accepted, trust boundaries, hard lines split into what the harness enforces and what is a rule only. |
| `docs/PRODUCT.md` | New. Product principles template: users, problem, principles as trade-offs, non-goals, measurable targets. |
| `docs/routines.md` | New. Recurring maintenance briefs, each with outcome, evidence, scope, cadence, and the check that proves it done. Routines open a PR and never merge. |
| `docs/hard-prompts.md` | New. Assignments that failed on the current model, with the date and model, to rerun when a newer one lands. |
| `AGENTS.md` | New "Decision criteria" section pointing to the files above and to `docs/design-guidelines.md`. |
| `docs/codebase-map.md` | Rows for the four new docs. |
| `scripts/bootstrap.sh` | Copies the four new docs into projects. |
| `scripts/check-template.sh` | Asserts bootstrap copied them. |
| `README.md` | Rows in the "What's inside" table. |

No helpers, no schema changes, no hook changes.

## Design decisions

- The threat model is `docs/threat-model.md`, not `docs/SECURITY.md`: GitHub shows a `SECURITY.md` in `docs/` as the repository's vulnerability-reporting policy, which a placeholder threat model is not.
- No `docs/DESIGN.md`. `docs/design-guidelines.md` already holds the design rules, and a second file would split them.
- `docs/threat-model.md` lists the hard lines the harness already enforces (deny rules, `protect-main.sh`) so the agent stops re-deriving them, and states that the file adds no permission: a risk marked accepted never loosens a deny rule or a hook.
- Routines are written as outcome briefs, not step lists. Scheduling them happens outside the repo.

## Verification

1. `bash scripts/check-template.sh` passes, including the new bootstrap assertion and the map and em dash checks.
2. `bash tests/hooks.test.sh` passes unchanged.
3. Bootstrap into an empty repo copies the four docs and lists their placeholders.
4. A fresh-context reviewer reads the diff and tries to break it.
