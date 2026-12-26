#!/usr/bin/env bash
set -u

root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root" || exit 1

steps=()
[ -f scripts/check-template.sh ] && steps+=("bash scripts/check-template.sh")

while IFS= read -r cmd; do
  [ -n "$cmd" ] && steps+=("$cmd")
done <<EOF2
$(awk -F'|' '$2 ~ /^ *(Lint|Build|Test) *$/ {print $3}' AGENTS.md 2>/dev/null | sed -nE 's/^[[:space:]]*`([^`]*)`[[:space:]]*$/\1/p' | grep -vE '<<[A-Z_]+>>|^n/a$')
EOF2

if [ "${#steps[@]}" -eq 0 ]; then
  echo "No checks configured: fill the Lint, Build, and Test rows of the Commands table in AGENTS.md (use n/a for a step the project does not have)."
  exit 0
fi

failed=""
for step in "${steps[@]}"; do
  echo "== $step"
  if ! bash -c "$step"; then
    failed="${failed}  ${step}"$'\n'
  fi
done

if [ -n "$failed" ]; then
  echo
  echo "Failed checks:"
  printf '%s' "$failed"
  exit 1
fi

echo "All checks passed."
