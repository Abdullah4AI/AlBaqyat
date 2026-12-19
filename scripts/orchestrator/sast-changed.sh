#!/usr/bin/env bash
# Static analysis on the Swift files changed between $BASE and $HEAD.
# Semgrep metrics stay off; rules come from the public registry (Swift and secrets).
set -uo pipefail
: "${BASE:?BASE not set}" "${HEAD:?HEAD not set}" "${ARTIFACTS:?ARTIFACTS not set}"

files=()
while IFS= read -r file; do
  [ -n "$file" ] && files+=("$file")
done < <(git diff --name-only --diff-filter=AMR "$BASE" "$HEAD" -- '*.swift')

if [ "${#files[@]}" -eq 0 ]; then
  echo "no changed Swift files"
  exit 0
fi

semgrep scan --config r/swift --config p/secrets --metrics=off --error --quiet \
  --json -o "$ARTIFACTS/semgrep.json" "${files[@]}"
