#!/usr/bin/env bash
# Merge one upstream release into the current branch and auto-resolve known
# fork conflicts. Exit 0 on a clean/auto-resolved merge, 2 if conflicts remain.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

TARGET_TAG="${1:-}"
MODE="${2:-merge}"
if [ -z "$TARGET_TAG" ]; then
  echo "usage: $0 <upstream-tag> [merge|verify]" >&2
  exit 1
fi

chmod +x scripts/resolve-fork-conflicts.sh scripts/verify-fork-invariants.sh scripts/merge-fork-readme.sh

if [ "$MODE" = "verify" ]; then
  scripts/verify-fork-invariants.sh
  exit 0
fi

if [ "$MODE" != "merge" ]; then
  echo "unknown mode: $MODE" >&2
  exit 1
fi

if git merge-base --is-ancestor "$TARGET_TAG" HEAD; then
  echo "already contains ${TARGET_TAG}"
  scripts/verify-fork-invariants.sh
  exit 0
fi

set +e
git merge "$TARGET_TAG" -m "Merge upstream OpnForm ${TARGET_TAG} into license-bypass."
merge_status=$?
set -e

if [ "$merge_status" -eq 0 ]; then
  scripts/resolve-fork-conflicts.sh "$TARGET_TAG" || true
  scripts/verify-fork-invariants.sh
  echo "clean merge of ${TARGET_TAG}"
  exit 0
fi

echo "Merge conflicts before auto-resolve:"
git diff --name-only --diff-filter=U || true

set +e
scripts/resolve-fork-conflicts.sh "$TARGET_TAG"
resolve_status=$?
set -e

REMAINING="$(git diff --name-only --diff-filter=U || true)"
if [ -n "$REMAINING" ] || [ "$resolve_status" -ne 0 ]; then
  echo "Remaining merge conflicts:"
  printf '%s\n' "${REMAINING:-unknown}"
  exit 2
fi

scripts/verify-fork-invariants.sh
echo "auto-resolved merge of ${TARGET_TAG}"
exit 0
