# Native dark appearance, unlimited tasbih, developer account

Completed locally on 2026-10-29 UTC. This source is newer than the user's previously uploaded TestFlight 1.1 (2). No version/build increment, distribution archive, upload or App Review submission was performed for these changes.

## Changes

- Page backgrounds resolve the semantic `systemBackground` at base level in dark appearance, yielding black on the tested iOS/iPadOS simulators. Light appearance keeps `systemGroupedBackground`. Library and Settings hide their automatic scroll backgrounds so they do not cover the page color. Native secondary card surfaces, primary/secondary text and toolbar materials remain adaptive.
- Standalone tasbih offers 33, 100, 1000 and **لا محدود / Unlimited / Sans limite**. Unlimited is stored as the named goal value zero in the existing JSON schema. It has no completion ring or completion haptic; accepted taps keep ordinary increment feedback. Goal changes, every count and explicit reset are saved immediately. Finite cycles keep their previous behavior and neither mode silently resets the cumulative count.
- Settings replaces only the company/source blurb with the developer row from Awqati: `person.fill`, localized developer label and a native `Abdullah4AI` link to `https://x.com/Abdullah4AI`. The verified reference is `/Users/abdullahalrashoudi/Documents/Codex/2026-10-24/task/awqati-mini/Shared/Views/SettingsCards.swift:244`. Awqati was read only. Catalog content, religious references, the reader source sheet, image-share attribution and `NOTICE.md` are retained.
- The tasbih goal label/menu stacks at accessibility text sizes. A native Menu with an explicit adaptive label avoids the native menu-picker's clipped multiline value at AX5. The count and selection remain accessible through their existing identifiers and values.

## Verification

| Check | Result | Evidence |
|---|---|---|
| Final Debug simulator build | Passed | `build/dark-mode-unlimited-final-build.log` |
| Counter feedback unit tests | 9 passed, 0 failures | `build/dark-mode-unlimited-tests.log`, `build/DarkModeUnlimited.xcresult` |
| Tasbih persistence unit tests | 6 passed, 0 failures | Same result bundle |
| Finite tasbih UI regression after final menu change | Passed, 81.399 seconds | `build/dark-mode-unlimited-final-ui-tests.log` |
| Unlimited tasbih UI after final menu change | Passed, 66.546 seconds | `build/DarkModeUnlimitedFinal.xcresult` |
| Duo inner and outer display, dark/light, folding and rotation | Visually checked; unlimited count 8 preserved | PNGs in this directory |
| iPad portrait/landscape, dark/light | Visually checked; unlimited count 1 preserved | PNGs in this directory |
| Largest accessibility text (AX5) | Goal menu and developer row visually checked; clipping found and fixed | `ipad-dark-AX5-unlimited-fixed.png`, `ipad-dark-AX5-goal-menu.png`, `ipad-dark-AX5-developer.png` |
| Existing signing/project settings | SHA-256 unchanged | `protected-project-hashes.json`, `verification.json` |

The unlimited UI scenario selected unlimited, counted to 7, changed to 100 and back without losing count, incremented to 8, backgrounded and reactivated, then terminated/relaunched and verified count 8 plus unlimited selection. The finite scenario preserved 7/100 through background, rotation, language switch and termination/relaunch, then confirmed and persisted an explicit reset. Unit coverage also crossed 1000 in unlimited mode without a completion event and checked finite-boundary feedback after changing modes.

The final menu change only affects presentation; the 15 model tests passed before it, and both UI tests were rerun successfully afterward. No broad catalog/image-sharing test rerun was needed because those files did not change. These are simulator results, not physical-device OS-eviction or tactile-feel tests. No new blocker remains for this source change.

## Representative screenshots

- `after-duo-inner-dark-library.png`: black split-view page with distinct native card surfaces and Arabic references.
- `duo-inner-dark-unlimited.png`: restored 8 in unlimited mode on the open display.
- `duo-outer-dark-unlimited.png` / `duo-outer-light-unlimited.png`: the same 8 after folding/rotation and appearance changes.
- `ipad-dark-settings.png` / `ipad-light-settings.png`: developer row replacing the source section.
- `ipad-dark-AX5-unlimited-fixed.png`: corrected large-text goal menu layout.

The `before-*` and `*-before-fix` images are diagnostic evidence, not final delivery screenshots. The earlier unsigned archive and uploaded TestFlight build do not contain this change. The version/build and signing configuration were deliberately left unchanged in the user's existing project.
