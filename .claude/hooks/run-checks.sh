#!/usr/bin/env bash
set -u

input=$(cat)

root=""
if command -v jq >/dev/null 2>&1; then
  root=$(printf '%s' "$input" | jq -r '.cwd // ""' 2>/dev/null || true)
  session=$(printf '%s' "$input" | jq -r '.session_id // ""' 2>/dev/null | tr -c 'A-Za-z0-9_-' '_')
  active=$(printf '%s' "$input" | jq -r '.stop_hook_active // false' 2>/dev/null || echo false)
fi
[ -n "$root" ] || root="${CLAUDE_PROJECT_DIR:-.}"
top=$(git -C "$root" rev-parse --show-toplevel 2>/dev/null || printf '%s' "$root")
check="$top/scripts/check.sh"
[ -f "$check" ] || exit 0

[ -n "${session:-}" ] || session=$(printf '%s' "$top" | cksum | cut -d' ' -f1)
state="${TMPDIR:-/tmp}/harness-checks-${session}"
max_tries="${HARNESS_MAX_CHECK_TRIES:-3}"
[ "${active:-false}" = "true" ] || rm -f "$state"

if output=$(bash "$check" 2>&1); then
  rm -f "$state"
  exit 0
fi

tries=$(cat "$state" 2>/dev/null || echo 0)
tries=$((tries + 1))
if [ "$tries" -ge "$max_tries" ]; then
  rm -f "$state"
  printf '{"systemMessage": "run-checks: scripts/check.sh still fails after %s tries. Letting the turn end; rerun the checks before merging."}\n' "$tries"
  exit 0
fi
echo "$tries" > "$state"

{
  echo "Checks failed (try ${tries} of ${max_tries}). Fix these before finishing:"
  printf '%s\n' "$output" | tail -n 40
} >&2
exit 2
