# Codebase map

Every file in the repo, what it is for, and what it depends on. **This file is
part of the definition of done: no new file lands without its row here, and no
file is deleted or renamed without its row being updated in the same change.**

The `definition-of-done` Stop hook blocks finishing a turn while an added or
renamed path has no row in this file, or a deleted path still has one.

Last regenerated: <<DATE>>.

## Layout

```
<<PROJECT_NAME>>/
├── AGENTS.md              working agreements (CLAUDE.md is a symlink to it)
├── CLAUDE.md              symlink to AGENTS.md
├── .mcp.json              project-scope MCP servers
├── skills-lock.json       records the vendored third-party skills and hashes
├── THIRD_PARTY_LICENSES.md  MIT notice for the vendored skills
├── .claude/               settings, hooks, skills, agents
├── REVIEW.md              instructions for code reviewers
├── .github/               pull request template, CODEOWNERS
├── scripts/check.sh       every check in one command
├── docs/                  map, error log, design guidelines, threat model, product principles, routines, hard prompts, MCP notes
└── mockups/               approved HTML mockups, one folder per design round
```

## Root

| File | Purpose |
| --- | --- |
| `AGENTS.md` | Working agreements for every agent and tool. `CLAUDE.md` symlinks to it. |
| `CLAUDE.md` | Symlink to `AGENTS.md`. |
| `.mcp.json` | Project-scope MCP server definitions. Empty until a server is added; see `docs/mcp.md`. |
| `skills-lock.json` | Records each vendored third-party skill's source, license, and sha256 of its folder. The template repository verifies it; the check script is not copied into projects. |
| `THIRD_PARTY_LICENSES.md` | MIT notice for the vendored skills. |
| `REVIEW.md` | Instructions for code reviewers (Claude Code Review, `/code-review`, `fresh-review`): what counts as Important, evidence rules, a cap of five nits. |
| `scripts/check.sh` | Single entry point for every check. Runs the Lint, Build, and Test commands from the AGENTS.md Commands table, skipping `n/a` and unfilled rows (plus the template self-check in the template repo). Used by the Stop hook and CI. |

## .claude/

| File | Purpose |
| --- | --- |
| `.claude/settings.json` | Shared Claude Code settings: permissions, hook wiring, attribution. |
| `.claude/hooks/no-em-dash.sh` | PreToolUse hook. Blocks em dashes in written files, commit messages, and PR bodies. |
| `.claude/hooks/protect-main.sh` | PreToolUse hook. Blocks force pushes, direct pushes to the default branch, and commits on it. |
| `.claude/hooks/definition-of-done.sh` | Stop hook. Blocks finishing while an added or renamed file has no row here, or a deleted file keeps one. |
| `.claude/hooks/session-start.sh` | SessionStart hook. Prints the working methods from `AGENTS.md`, then the newest error log entries. Runs on startup, resume, clear, and compact. |
| `.claude/hooks/run-checks.sh` | Stop hook. Runs `scripts/check.sh`; on failure exits 2 so Claude fixes it, and lets the turn end after three failed tries. |
| `.claude/skills/deploy/SKILL.md` | `/deploy`: verify, migration gate, fresh review, PR, squash-merge, report, reset the branch. |
| `.claude/skills/mockup-round/SKILL.md` | Interview, mockup, guideline check, approval gate, plan, build for UI work. |
| `.claude/skills/log-error/SKILL.md` | Search the error log, then add an entry in the fixed format. |
| `.claude/skills/fresh-review/SKILL.md` | Dispatch the adversarial reviewer on a diff with no author context. |
| `.claude/skills/verify/SKILL.md` | Prove a change works in a running instance: clean start, exercise the change, one failing case, show the evidence. |
| `.claude/skills/caching/SKILL.md` | Scaling skill: add or fix a shared cache (Redis cache-aside with stampede protection, Fabric Warehouse result set caching), gated on hit rate and a stated staleness budget. |
| `.claude/skills/background-jobs/SKILL.md` | Scaling skill: move slow or rate-limited work into a queue (Postgres `SKIP LOCKED` job table with leases and crash recovery), with idempotent side effects and error classes. |
| `.claude/skills/database-indexes/SKILL.md` | Scaling skill: fix slow queries from the query plan, with index design for Postgres and SQL Server and `CLUSTER BY` for Fabric Warehouse. |
| `.claude/skills/load-testing/SKILL.md` | Scaling skill: turn expected traffic into a target, run a Locust step and spike test after a safety gate, and name the first bottleneck. |
| `.claude/skills/horizontal-scaling/SKILL.md` | Scaling skill: decide whether more instances help, remove local state, budget database connections, health checks, shutdown order, and autoscaling limits. |
| `.claude/skills/apple-design/` | Vendored third-party skill: Apple-style typography, motion, and interaction principles. Required in the mockup step. |
| `.claude/skills/emil-design-eng/` | Vendored third-party skill: interaction polish and the details that make components feel right. Required in the mockup step. |
| `.claude/skills/animate/` | Vendored third-party skill: building an animation from the decision to animate through the curve. Required when a mockup shows motion. |
| `.claude/skills/review-animations/` | Vendored third-party skill: reviewing existing motion against standards. Required after a build that includes motion. |
| `.claude/skills/brag-slim/` | Vendored third-party skill (`latent-spaces/brag`): turns a project or website into a short launch video. Optional, not part of the mockup flow. |
| `.claude/skills/break-ui/` | Vendored third-party skill: worst-case data pass over a piece of UI. Required before a mockup is presented. |
| `.claude/agents/adversarial-reviewer.md` | Read-only reviewer agent. Every objection quotes the exact line. |

## .github/

| File | Purpose |
| --- | --- |
| `.github/pull_request_template.md` | PR body: change, verification, review outcome, known gaps. |
| `.github/CODEOWNERS` | Requires an owner's review for changes to CI, Claude settings and hooks, `scripts/check.sh`, `REVIEW.md`, and `AGENTS.md`. |

## docs/

| File | Purpose |
| --- | --- |
| `docs/codebase-map.md` | This file. |
| `docs/error-log.md` | Every error hit, with cause, resolution, and prevention. Search it first. |
| `docs/design-guidelines.md` | Thirty-one rules against generated-looking visual and copy patterns, plus a list of component sources and how to use them. Mockups are checked against it. |
| `docs/mcp.md` | How MCP servers are wired into the project and how to add one safely. |
| `docs/threat-model.md` | Threat model: assets, actors, risks in scope and accepted, trust boundaries, hard lines split into enforced and rule only. Not named SECURITY.md, which GitHub would show as the vulnerability-reporting policy. Read before security judgment calls. |
| `docs/PRODUCT.md` | Product principles: users, problem, trade-offs, non-goals, measurable targets. Read before product judgment calls. |
| `docs/routines.md` | Outcome briefs for recurring maintenance routines. Each opens a pull request and never merges. |
| `docs/hard-prompts.md` | Assignments too hard for the current model, with their success check, to rerun on newer models. |
| `docs/screenshots/` | Before and after screenshots of front-end changes, one folder per feature. Created by the first UI change. |

## mockups/

| File | Purpose |
| --- | --- |
| `mockups/README.md` | Mockup conventions and the table of design rounds. |

## Template repo only

These rows describe files that exist in the template repository and are not
copied into a project by `scripts/bootstrap.sh`.

| File | Purpose |
| --- | --- |
| `README.md` | What the template is, how to adopt it, what each piece does. |
| `LICENSE` | MIT license. |
| `.gitignore` | Ignored paths, including `brag-output/` from the optional `brag-slim` skill. |
| `.github/workflows/check.yml` | CI: runs `scripts/check.sh` on every PR and push to main. |
| `scripts/bootstrap.sh` | Copies the harness into a target project without overwriting existing files. |
| `scripts/check-skills.sh` | Verifies each `skills-lock.json` entry (folder, frontmatter name, license, sha256). `--hash <dir>` prints a folder hash for updating the lockfile. |
| `scripts/check-template.sh` | Self-check: JSON validity, symlink, skill and agent frontmatter, hook modes, vendored skill hashes and the required-skills table, forbidden characters, leftover project names. |
| `tests/hooks.test.sh` | Feeds fixture JSON to every hook and asserts the exit codes. |
| `docs/superpowers/specs/` | Written designs for planned work on the template, dated. Approved before the plan is written. |
| `docs/superpowers/plans/` | Implementation plans for that work, dated. |
| `docs/assets/hero.svg` | Hero graphic shown at the top of `README.md`. |
