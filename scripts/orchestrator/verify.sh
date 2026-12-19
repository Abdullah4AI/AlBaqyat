#!/usr/bin/env bash
# Open the built app on the task's own simulator in Arabic, English and French, and save evidence:
# one screenshot per language, a timestamped step trace and the SHA-256 of every picture.
# The app keeps its language in its own saved state, not in the system's, so each launch starts
# from a fresh state file made here (the app's -ui-testing state, never the user's progress file).
# Needs $SIM, $DERIVED and $ARTIFACTS (set by the manager); the build gate must have run first.
set -uo pipefail
: "${SIM:?SIM not set}" "${DERIVED:?DERIVED not set}" "${ARTIFACTS:?ARTIFACTS not set}"

OUT="$ARTIFACTS/verify"
mkdir -p "$OUT"
TRACE="$OUT/trace.txt"
: > "$TRACE"
APP="$DERIVED/Build/Products/Debug-iphonesimulator/AlBaqyat AlSalehat.app"
BUNDLE=ai.abdullah4.baqyat.redevelopment

step() { printf '%s %s\n' "$(date -u +%H:%M:%SZ)" "$*" | tee -a "$TRACE"; }
fail() { step "FAIL: $*"; exit 1; }

[ -d "$APP" ] || fail "built app not found at $APP"

step "boot simulator $SIM"
xcrun simctl boot "$SIM" 2>/dev/null || true
xcrun simctl bootstatus "$SIM" -b > /dev/null 2>&1 || fail "simulator did not boot"

step "install the app"
xcrun simctl install "$SIM" "$APP" || fail "install failed"
DATA=$(xcrun simctl get_app_container "$SIM" "$BUNDLE" data) || fail "the app's data folder was not found"
STATE="$DATA/Library/Application Support/Baqyat"
mkdir -p "$STATE"

for lang in ar en fr; do
  step "open in $lang"
  xcrun simctl terminate "$SIM" "$BUNDLE" > /dev/null 2>&1 || true
  printf '{"readingAnchors":{},"counts":{},"favorites":[],"splitFavoriteExclusions":[],"tasbihCount":0,"tasbihGoal":33,"dailyTotals":{},"textSize":28,"showDiacritics":true,"appearance":"system","hapticsEnabled":true,"language":"%s"}' "$lang" > "$STATE/ui-testing.json"
  xcrun simctl launch "$SIM" "$BUNDLE" -ui-testing >> "$TRACE" 2>&1 || fail "the app did not open in $lang"
  sleep 6
  xcrun simctl io "$SIM" screenshot "$OUT/home-$lang.png" > /dev/null 2>&1 || fail "no screenshot in $lang"
  running=$(xcrun simctl spawn "$SIM" launchctl list 2>/dev/null | grep -c "UIKitApplication:$BUNDLE" || true)
  [ "${running:-0}" -ge 1 ] || fail "the app is not running 6 seconds after opening in $lang (a crash?)"
  # The app writes its state back at the day check on launch. A state it could not read is never
  # written over, so the language still being there, with a day, shows it read this one.
  grep -q "\"language\":\"$lang\"" "$STATE/ui-testing.json" && grep -q '"adhkarDayStamp"' "$STATE/ui-testing.json" \
    || fail "the app did not read its saved state in $lang"
  step "open in $lang; saved home-$lang.png"
done

xcrun simctl terminate "$SIM" "$BUNDLE" > /dev/null 2>&1 || true
(cd "$OUT" && shasum -a 256 ./*.png > sha256.txt)
step "PASS"
