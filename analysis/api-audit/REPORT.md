# Supported API audit — AlBaqyat AlSalehat

Completed 2026-10-29 UTC in the existing project. No signing, deployment-target, version/build, distribution archive or upload changes were made.

## Fixes

1. `App/Components/BaqyatTheme.swift:17`: replaced the iOS 17-deprecated `UITraitCollection(traitsFrom:)` initializer with `traits.modifyingTraits { $0.userInterfaceLevel = .base }`. This copies the incoming trait collection and changes only the interface level; dark pages remain the semantic base `systemBackground`, while the light branch and native secondary surfaces remain unchanged.
2. `Tests/CounterFeedbackTests.swift:133`: removed an unnecessary `try` and nonneeded `throws` from the restored-counter feedback test. Its closure does not throw. This was a compiler warning, not a deprecated API.

The installed SDK's `UIKit.framework/Headers/UITraitCollection.h:33` marks the old initializer deprecated in iOS 17. The UIKit Swift interface's iOS 17 extension supplies `modifyingTraits(_:)`; no compatibility fallback is needed because the app's minimum target is iOS 17.0.

## Scope and compatibility

- Reviewed all **25 first-party Swift files**: 15 app, 6 unit-test and 4 UI-test files. Their project enrollment matches the files on disk exactly, with no omitted sources, source exclusions or conditional compilation branches. See `source-enrollment.json`.
- Checked current compiler output plus likely legacy API families across SwiftUI navigation/modifiers, UIKit traits/haptics/sharing/accessibility, image rendering, Foundation and XCTest. No additional currently deprecated API use was identified against the installed SDK.
- Xcode **27.1 (27A9275)**, SDK **iOS 27.1**, Apple Swift compiler **6.4**. Project minimum: **iOS/iPadOS 17.0**, device families **1 and 2**, `iphoneos` and `iphonesimulator`; Mac Catalyst is disabled.
- `SWIFT_VERSION = 5.0` is a supported language compatibility mode, not a deprecated API. It was not changed as part of this focused API audit.
- Existing haptic constructors and SwiftUI `.tabItem` carry future deprecation markers in this SDK, not a current deprecation version. Their newer alternatives start at iOS 17.5 and iOS 18 respectively. Retaining supported calls preserves iOS 17 compatibility. CoreText, `UIGraphicsImageRenderer`, `UIActivityViewController`, accessibility announcements, two-argument `onChange` and value-based animation are valid uses and were retained.
- No warning suppression was added or found in the reviewed project/generator settings.

## Final verification

| Check | Result | Evidence |
|---|---|---|
| Clean Debug app + unit/UI test build | Passed | `build/api-audit-final-clean-test.log` |
| Fresh Release device build (unsigned) | Passed | `build/api-audit-clean-device-build.log` |
| All unit tests | **40 passed, 0 failures** | `build/APIAuditFinal.xcresult` |
| Finite and unlimited tasbih persistence UI tests | **2 passed, 0 failures** | Same result bundle |
| Final Swift source/compiler warnings | **0**, including **0 deprecations** | Final clean test and Release build logs |
| Dark/light Arabic RTL reader | Visually checked on iPadOS 27.0 simulator | `ipad-dark-rtl-reader.png`, `ipad-light-rtl-reader.png` |
| Project/config/resource preservation | Only the two source files above changed among 39 snapshotted files | `before-hashes.json`, `verification.json` |

The final UI tests again verified finite 7/100 restoration after backgrounding, rotation, language switch and process termination, plus persisted explicit reset; unlimited count 8 and its selected mode survived finite/unlimited transitions, backgrounding and termination/relaunch.

## Remaining tool messages and limits

- Xcode's `appintentsmetadataprocessor` reports: `Metadata extraction skipped, no AppIntents.framework dependency found` (once per built app/test product, three occurrences in the final simulator build and one in the device build). The app declares no App Intents. This is a tool metadata warning, not a deprecated API; it remains visible and was not suppressed.
- The test driver also logs SDK build-number parsing (`invalidDigitCount`) and debugger-version lookup (`noURL`) diagnostics. Tests and builds completed successfully; these are retained in the logs, not represented as application source errors.
- Runtime checks used iOS 27.1 and iPadOS 27.0 simulators. An iOS 17 runtime was not installed, so minimum-version compatibility is compiler/availability checked, not an iOS 17 physical-device test.
- This establishes no deprecated use found in the reviewed source and compiled configurations against this SDK. It does not guarantee that future SDKs will never deprecate currently supported APIs. Older supported APIs were not removed merely because newer alternatives exist.

The local source is newer than the user's existing TestFlight 1.1 (2). This audit did not create or upload another distribution build.
