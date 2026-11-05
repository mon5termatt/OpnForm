#!/usr/bin/env bash
# Rebuild README.md as: fork letter/snippets on top, upstream README below.
# Used by sync-upstream.yml so README conflicts never block a release sync.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

UPSTREAM_REF="${1:-}"
if [ -z "$UPSTREAM_REF" ]; then
  echo "usage: $0 <upstream-ref>" >&2
  exit 1
fi

FORK_START='<!-- BEGIN FORK README -->'
FORK_END='<!-- END FORK README -->'
UPSTREAM_START='<!-- BEGIN UPSTREAM README -->'
UPSTREAM_END='<!-- END UPSTREAM README -->'

OUR_README="$(git show HEAD:README.md 2>/dev/null || cat README.md)"
UPSTREAM_README="$(git show "${UPSTREAM_REF}:README.md")"

extract_between() {
  local text="$1" start="$2" end="$3"
  printf '%s\n' "$text" | awk -v start="$start" -v end="$end" '
    $0 == start {grab=1; next}
    $0 == end {grab=0; next}
    grab {print}
  '
}

FORK_BODY="$(extract_between "$OUR_README" "$FORK_START" "$FORK_END")"
if [ -z "$FORK_BODY" ]; then
  # First run / markers missing: keep our whole README as the fork section.
  FORK_BODY="$OUR_README"
fi

# Refresh the open-letter day count from the fork creation date (2026-07-12 UTC).
FORK_EPOCH="$(date -u -d '2026-07-12' +%s 2>/dev/null || date -u -j -f '%Y-%m-%d' '2026-07-12' +%s)"
NOW_EPOCH="$(date -u +%s)"
DAYS=$(( (NOW_EPOCH - FORK_EPOCH) / 86400 ))
FORK_BODY="$(
  printf '%s\n' "$FORK_BODY" | sed -E \
    "s/As of this writing: \*\*[0-9]+ days\*\*/As of this writing: **${DAYS} days**/g"
)"

{
  printf '%s\n' "$FORK_START"
  printf '%s\n' "$FORK_BODY"
  printf '%s\n\n' "$FORK_END"
  printf '%s\n' "$UPSTREAM_START"
  printf '%s\n' "$UPSTREAM_README"
  printf '%s\n' "$UPSTREAM_END"
} > README.md

echo "Rebuilt README.md (fork snippets + upstream ${UPSTREAM_REF} below, day count=${DAYS})."
