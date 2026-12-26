# <<PROJECT_NAME>>

<<ONE_LINE_DESCRIPTION>>

`CLAUDE.md` is a symlink to this file, so Claude Code, Codex, Cursor, and other
tools read the same guidance.

This file holds only what an agent cannot learn from the code. Rules that a
hook, a deny rule, or CI enforces are listed once, briefly, so auto mode and
cloud threads know they exist; the enforcement is the real rule.

## Commands

Skills read this table, and `scripts/check.sh` runs its Lint, Build, and Test
commands, so keep it true. Write `n/a` for a step the project does not have.

| Purpose | Command |
| --- | --- |
| Install | `<<INSTALL_COMMAND>>` |
| Dev server | `<<DEV_COMMAND>>` |
| Demo instance | `<<DEMO_COMMAND>>` |
| Build | `<<BUILD_COMMAND>>` |
| Lint | `<<LINT_COMMAND>>` |
| Test | `<<TEST_COMMAND>>` |
| All checks | `bash scripts/check.sh` |
| Deploy target | `<<DEPLOY_TARGET>>` (default branch: `<<DEFAULT_BRANCH>>`) |

## Working methods

1. Write a plan before a change with three or more moving parts, and include
   how you will verify it, because the verification step is the one that gets
   skipped when it is not written down.
2. Have a fresh-context reviewer try to break a change before it merges (the
   `fresh-review` skill or `/code-review`), because the author reviews what
   they meant to write, not what they wrote. Reviewers follow `REVIEW.md`.
3. When the user corrects a mistake, add the rule here or to a skill in the
   same session, so the correction outlives the conversation.
4. Before calling a change done, run the `verify` skill: exercise the changed
   flow in a running instance and show the output, because a passing build
   only proves the code compiles.
5. Start from a bug report without asking which log to read; the logs, the
   error, and the failing check are enough.

## Enforced elsewhere

- `scripts/check.sh` runs at the end of every turn (Stop hook) and on every PR
  (CI). A failing check sends Claude back to fix it.
- Every added, renamed, or deleted file needs its row in
  [`docs/codebase-map.md`](./docs/codebase-map.md); the Stop hook checks it.
- No em dashes anywhere in the repo, because the house style uses periods,
  commas, colons, or parentheses instead; a PreToolUse hook blocks them. En
  dashes stay allowed in numeric ranges.
- No pushes or commits to the default branch, and no force pushes; a hook and
  branch protection block them.
- Destructive git commands, merging PRs, and reading `.env` files are denied in
  `.claude/settings.json`, because none of them can be taken back.

## Code rules

- Fix every instance of a bug pattern, not only the reported one, because the
  others ship the same bug.
- Prefer the fix that removes code over the one that adds a flag or a layer.
- Fix at the shared layer all paths flow through. Shared layers in this
  project: <<SHARED_LAYERS>>
- Leave no comments in the code; put rationale in commit messages, PR
  descriptions, or docs, so it does not go stale next to the code.
- Rerun the full suite after a rebase, because new upstream work can break a
  branch that passed before.
- Add schema changes as new migrations and never edit an applied one, because
  the live database already ran the old version.
- Confirm with the user before the first write to a live system; the demo
  instance (`<<DEMO_COMMAND>>`) uses seeded data and is safe to change.
- Front-end changes ship with before and after screenshots of the running app,
  under `docs/screenshots/<feature>/`.
- Search [`docs/error-log.md`](./docs/error-log.md) before debugging, and log
  every error you hit with the `log-error` skill.

## Decision criteria

Read the file that holds the team's criteria before a judgment call, because
without it an agent guesses at risks and priorities and either blocks
reasonable designs or waves through real problems.

| Call | File |
| --- | --- |
| Security: dependencies, network calls, auth, data exports, permissions | [`docs/threat-model.md`](./docs/threat-model.md) |
| Product: what to build, what to leave out, which behavior to pick | [`docs/PRODUCT.md`](./docs/PRODUCT.md) |
| Design: screens, components, copy | [`docs/design-guidelines.md`](./docs/design-guidelines.md) |

A risk marked accepted in `docs/threat-model.md` is not a reason to block a
design, and it never loosens a deny rule or a hook. When a call is not covered,
ask, then record the answer in the file in the same session.

Recurring maintenance briefs live in [`docs/routines.md`](./docs/routines.md);
a routine opens a pull request and never merges. Assignments that were too hard
for the current model go in [`docs/hard-prompts.md`](./docs/hard-prompts.md)
with their success check, to rerun when a newer model lands.

## UI work

New screens, components, and visible redesigns go through the `mockup-round`
skill (interview, mockup, approval, plan, build) before any code, because the
mockup is the cheap place to iterate. Bug fixes, refactors, and backend work
skip it. Mockups must follow
[`docs/design-guidelines.md`](./docs/design-guidelines.md); where a design skill
disagrees with the guidelines, the guidelines win.

### Required design skills

These are vendored in `.claude/skills/` and pinned in `skills-lock.json`. Invoke
each with the specific screen and question, because a bare call returns only a
greeting.

| When | Skill | Required |
| --- | --- | --- |
| Mockup step | `apple-design`, `emil-design-eng` | Yes |
| Mockup step | `impeccable` | If installed |
| Mockup shows motion | `animate` | Yes |
| Before presenting the mockup | `break-ui` | Yes |
| After a build with motion | `review-animations` | Yes |

Only the user can run `review-animations`, so ask them to run
`/review-animations` and wait for the result.

Vendored skills are kept verbatim, so the em dash and no-comments rules do not
apply inside their folders.

## Project notes

<<PROJECT_NOTES>>
