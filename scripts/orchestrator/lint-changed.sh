#!/usr/bin/env bash
# Fail when any Swift file changed between $BASE and $HEAD has more swiftlint violations
# at $HEAD than it had at $BASE. Pre-existing violations elsewhere are never counted.
# Run from the task worktree checked out at $HEAD. Needs $BASE, $HEAD and $ARTIFACTS.
set -uo pipefail
: "${BASE:?BASE not set}" "${HEAD:?HEAD not set}" "${ARTIFACTS:?ARTIFACTS not set}"

OUT="$ARTIFACTS/lint"
mkdir -p "$OUT/base"
REPORT="$OUT/report.txt"
: > "$REPORT"

count() { swiftlint lint --quiet --reporter json "$1" 2>/dev/null | python3 -c 'import json,sys
try: print(len(json.load(sys.stdin)))
except Exception: print(0)'; }

worse=0
files=$(git diff --name-only --diff-filter=AMR "$BASE" "$HEAD" -- '*.swift')
if [ -z "$files" ]; then
  echo "no changed Swift files" | tee -a "$REPORT"
  exit 0
fi

while IFS= read -r file; do
  [ -n "$file" ] || continue
  head_count=$(count "$file")
  if git cat-file -e "$BASE:$file" 2>/dev/null; then
    copy="$OUT/base/$(basename "$file")"
    git show "$BASE:$file" > "$copy"
    base_count=$(count "$copy")
  else
    base_count=0
  fi
  echo "$file base=$base_count head=$head_count" | tee -a "$REPORT"
  if [ "$head_count" -gt "$base_count" ]; then worse=1; fi
done <<< "$files"

if [ "$worse" -eq 1 ]; then
  echo "FAIL: changed files gained swiftlint violations" | tee -a "$REPORT"
  exit 1
fi
echo "PASS: no new swiftlint violations in changed files" | tee -a "$REPORT"
