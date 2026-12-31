#!/usr/bin/env bash
# Meaningful-names guard (see AGENTS.md "NAMING LAW").
#
# Purpose: fail CI if a development-sequence name (a round label such
# as wave/phase/sprint combined with a number) re-enters the source as
# a path, identifier, comment or doc reference. Names must describe
# the domain behaviour, never the order the work happened in.
# Dependencies: bash + grep + git (falls back to find without git).
# Allowlist (history only): CHANGELOG.md and
# docs/audits/meaningful-names/. This script is excluded from its own
# content scan because it contains the forbidden pattern itself.
set -euo pipefail
cd "$(dirname "$0")/.."

pattern='(wave|phase|sprint)[ _-]?[0-9]|master[ _-]wave'

fail=0

# 1. Paths: every tracked file except the history allowlist.
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  paths=$(git ls-files --cached --others --exclude-standard)
else
  paths=$(find . -path ./build -prune -o -type f -print | sed 's|^\./||')
fi
bad_paths=$(printf '%s\n' "$paths" \
  | grep -vE '^(CHANGELOG\.md|docs/audits/meaningful-names/)' \
  | grep -iE "$pattern" || true)
if [ -n "$bad_paths" ]; then
  echo "FAIL: sequence-numbered paths (rename to a domain name):"
  echo "$bad_paths"
  fail=1
fi

# 2. Content: source, tests and docs (history allowlist excluded).
bad_content=$(grep -rInE "$pattern" \
  lib test integration_test docs README.md CONTRIBUTING.md AGENTS.md \
  --exclude-dir=meaningful-names 2>/dev/null \
  | grep -v 'test/meaningful_names_guard_test.dart' || true)
if [ -n "$bad_content" ]; then
  echo "FAIL: sequence-numbered names in source/docs (use domain terms):"
  echo "$bad_content"
  fail=1
fi

if [ "$fail" -ne 0 ]; then
  echo "See AGENTS.md NAMING LAW. Rename; do not extend the allowlist."
  exit 1
fi
echo "meaningful-names guard: clean"
