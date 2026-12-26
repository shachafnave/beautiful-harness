---
name: verify
description: "Prove a change works in a running instance before calling it done: start the app from a clean state, exercise the changed flow, try a case that should fail, and show the output or a screenshot. Use at the end of any change, before opening a PR."
---

# Verify

A passing `scripts/check.sh` proves the code builds and the tests pass. This
skill proves the changed behavior works.

1. Start from a clean state, the way a fresh clone would: run the Install
   command, then the Demo instance command from the table in `AGENTS.md`, so
   the instance uses seeded data. If the project has no demo instance, use the
   Dev server with seed data and say so.
2. Exercise the part you changed, through the same surface a user would: the
   page, the endpoint, or the CLI command. Headless is fine.
3. Try one case that should fail (bad input, a missing record, a user without
   access) and confirm it fails the way it should.
4. Show the evidence in your reply: the command output, the response body, or a
   screenshot. For front-end changes, save before and after screenshots under
   `docs/screenshots/<feature>/`.
5. If anything did not behave as expected, say so plainly and fix it before
   reporting the change as done.
