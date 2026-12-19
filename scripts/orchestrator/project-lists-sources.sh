#!/usr/bin/env bash
# Every Swift file under App/, Tests/ and UITests/ at $HEAD is compiled by its target. The project
# names its files one by one, so a new file it does not name is never compiled and its tests never
# run. Reads only the commit, never the worktree. Needs $HEAD.
set -uo pipefail
: "${HEAD:?HEAD not set}"

project=$(git show "$HEAD:Baqyat.xcodeproj/project.pbxproj") || { echo "FAIL: $HEAD has no Baqyat.xcodeproj"; exit 1; }
missing=0
count=0
while IFS= read -r file; do
  case "$file" in *.swift) ;; *) continue ;; esac
  count=$((count + 1))
  # The file's own reference, then its place in a Sources phase.
  if ! grep -qF "path = $file;" <<< "$project" && ! grep -qF "path = \"$file\";" <<< "$project"; then
    echo "FAIL: the project does not name $file"; missing=1; continue
  fi
  if ! grep -qF "$(basename "$file") in Sources" <<< "$project"; then
    echo "FAIL: no target compiles $file"; missing=1
  fi
done < <(git ls-tree -r --name-only "$HEAD" -- App Tests UITests)
[ "$count" -gt 0 ] || { echo "FAIL: no Swift file found at $HEAD"; exit 1; }
[ "$missing" -eq 0 ] || exit 1
echo "PASS: all $count Swift files are compiled"
