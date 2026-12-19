#!/bin/bash
set -euo pipefail
TASK_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$TASK_ROOT"
/usr/bin/python3 scripts/generate_project.py
ACTION="${1:-build}"
if [[ "$ACTION" != "build" && "$ACTION" != "test" && "$ACTION" != "build-for-testing" ]]; then
  echo "Usage: script/build.sh [build|test|build-for-testing] [simulator-UDID]" >&2
  exit 2
fi
if [[ -n "${2:-}" ]]; then
  DESTINATION="platform=iOS Simulator,id=$2"
elif [[ "$ACTION" == "test" ]]; then
  echo "A dedicated simulator UDID is required for test. Run: xcrun simctl list devices available" >&2
  exit 2
else
  DESTINATION="generic/platform=iOS Simulator"
fi
exec /usr/bin/xcodebuild -project Baqyat.xcodeproj -scheme 'AlBaqyat AlSalehat' \
  -configuration Debug -destination "$DESTINATION" \
  -parallel-testing-enabled NO \
  -derivedDataPath "$TASK_ROOT/build/DerivedData" \
  CODE_SIGNING_ALLOWED=NO "$ACTION"
