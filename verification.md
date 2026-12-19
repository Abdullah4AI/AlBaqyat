# AlBaqyat AlSalehat 1.1 — verification and handoff

## Latest image-sharing correction — local only

Removed duplicate Arabic image captions; selected original text, translations, source and complete pagination remain. Native UIImage sharing now offers Save Image/Save Images with an add-only Photos usage description. Saving was verified on dedicated iPhone/Duo/iPad simulators; denial leaves the preview usable, and repeated sharing or changing entries does not reuse stale content. Duo inner presentation and Save 4 Images for the long record were also checked. Final60unit tests passed; zero Swift source/deprecation warnings remain. No archive or upload was made. See [the report and actual image evidence](analysis/image-share-fix/REPORT.md) and [machine-readable verification](analysis/image-share-fix/verification.json).

## Prior reader update — local only

Completion of a finite dhikr now smoothly advances to the next visible card, with no advance for partial taps, restored state or the last entry. Nine reviewed category-local display selections reduce morning from 28 to 26 and evening from 27 to 24 while preserving all 887 original records, sources, translations, saved IDs and favorites. Search/favorites can still open each original record. Visible helper/promotional copy was removed across all screens and Arabic/English/French; functional states, religious references and nonvisual accessibility hints remain. Native tab labels now refresh correctly when writing direction changes.

Final Duo verification passed **56 unit + four UI tests (60 total)**. Additional staged checks include 11 distinct successful UI scenarios, iPad reader advance and all tabs/languages in dark appearance at the largest text size. Zero Swift source/deprecation warnings; the existing App Intents metadata-tool warning remains. Original catalog, icon and user signing configuration match the pre-change hashes. No archive or upload was made. See [the complete report](analysis/reader-update/REPORT.md), [duplicate review](analysis/reader-update/duplicate-review.md), [copy inventory](analysis/reader-update/removed-copy.md) and [machine-readable evidence](analysis/reader-update/verification.json).

## Prior contrast and daily reset update — local only

The home hero and reading preview now use clear semantic secondary surfaces over the native black page canvas, with primary text and subtle adaptive borders. Light appearance is retained. The hero metadata stacks at accessibility text sizes to keep its numbers readable in a narrow RTL sidebar.

Adhkar counters now reset when the device-local calendar date changes, with checks on cold launch, foreground, local midnight and time/timezone notifications. Standalone tasbih count and finite/unlimited goal, favorites, settings, reading anchors and history remain preserved. Legacy progress without a date adopts its first known day before future resets. A clean build passed all 47 unit and six UI tests (53 total), including finite/unlimited tasbih termination/relaunch. No Swift warnings occurred; the existing App Intents metadata-tool warning remains. See [the complete combined report](analysis/contrast/REPORT.md) for evidence and limits.

## Latest supported API audit

Replaced the deprecated trait-collection initializer with the iOS 17 `modifyingTraits` API and removed an unnecessary test `try`. All 25 Swift sources were reviewed and compiled. Clean Debug app/test and fresh unsigned Release device builds succeeded, with zero Swift source warnings/deprecations; 40 unit tests and both tasbih persistence UI tests passed. The App Intents metadata tool warning remains visible. Existing project/signing settings are unchanged, and no new build was uploaded. See [the complete audit and limitations](analysis/api-audit/REPORT.md).

## Latest local update — not uploaded

The current source adds native black page backgrounds in dark appearance, unlimited standalone tasbih with immediate count/selection persistence, and the verified Awqati developer account row in Settings. Light appearance, native secondary cards and religious references remain intact. The final simulator build passed; 15 focused unit tests and both tasbih UI persistence scenarios passed. Both UI scenarios were rerun after fixing the goal menu for the largest accessibility text size. Actual Duo inner/outer and iPad dark/light screenshots are recorded in [the focused report](analysis/dark-mode/README.md).

The user's Xcode project, generator and Info.plist hashes are unchanged. The user previously uploaded 1.1 (2), which was verified as Testing in the Internal group of App Store Connect app 6828616045. **The following historical archive details concern the earlier release; this local update has not been archived for distribution or uploaded.**

## Earlier release verification

Verified locally on 2026-10-29. Version **1.1 (build 2)** is a new SwiftUI implementation with an offline catalog and separate development bundle ID, `ai.abdullah4.baqyat.redevelopment`. The product/display name is **AlBaqyat AlSalehat**, with Arabic **الباقيات الصالحات**. Shared scheme **AlBaqyat AlSalehat** is available; **Baqyat** remains a development alias and the Swift module name. The requested original Icon Composer document and six appearance exports are complete. The post-icon archive result is tracked below; final source delivery supersedes the earlier interim packages. The installed original application and its user data were not replaced or modified.

## Implemented scope

Four tabs: الأذكار، السبحة، الإنجازات، الإعدادات. The library contains 608 categories and 887 retained Arabic records, the source category hierarchy and order, morning/evening shortcuts, diacritic-insensitive search, bookmarks, original narration/reference details, text sharing and category-specific repetition counters. The standalone tasbih supports cycle lengths 33/100/1000 and continues counting beyond a completed cycle. Preferences, reading-card anchors, counts and daily statistics persist locally. Arabic RTL, Dynamic Type, light/dark appearance, accessible controls and native compact/split navigation are implemented. الكنوز and its exclusive content are excluded.

Version 1.1 adds persisted Arabic/English/French language selection, localized basic navigation/settings, all recovered publisher-authored translations and multilingual search. The Arabic text remains visible; an available translation follows it. Missing translations show an explicit notice and retain the Arabic. Additional source notes and citations remain in their original Arabic.

Image sharing produces actual PNG files at 1080 × 1350 or 1080 × 1920. Arabic is always included, optionally accompanied by English/French. The complete chosen text and source continue across numbered pages using CoreText layout, with Arabic direction, fixed readable contrast and the original-edition attribution on each page. A preview lets the user inspect every page before opening the native share sheet. Temporary files are cleaned up after dismissal/cancellation. No message or external sharing destination was selected during verification.

## Counting feedback

The shared `CountingHaptics` dispatcher emits a light impact for an accepted count and a success notification for completion. Completion replaces the ordinary pulse. Prescribed dhikr targets notify once until an explicit reset; standalone tasbih notifies at each exact multiple of its selected cycle length while retaining the cumulative count. Disabled feedback is silent, its preference is saved immediately, and restoring state does not replay feedback. Seven passing unit tests cover these rules. The simulator verifies event selection/persistence, not the physical sensation; UIKit manages hardware availability and system settings.

## Standalone tasbih persistence

`AppStore` saves the complete state by synchronous atomic JSON-file replacement after each increment, goal change and explicit reset. Saving does not depend on background, termination or deinitialization callbacks. Completing a cycle, changing the date/language or rotating the interface does not intentionally reset the count. The explicit reset persists zero while preserving the selected cycle length and lifetime statistics. An unreadable existing progress file is preserved and further writes are blocked with a visible error rather than overwriting it.

The persistence audit found this behavior already implemented in the new app; the added focused tests verify it rather than introducing a second persistence mechanism. The standalone counter has no separate selected-dhikr field: it persists its exact count and cycle length. Library reading/counter selections are stored separately.

Four passing persistence unit tests read the saved JSON immediately after each tap while the store is still alive, restore exactly 7 with cycle length 100, check that count 34 survives completion of the 33-count cycle and a later date, preserve progress through all three languages, and verify an explicit reset survives reload without deleting lifetime totals.

**The standalone UI test passed again after renaming/haptic changes** in 79.268 seconds: it restored exactly 7 with cycle length 100 after Home/foreground, rotation, an English switch, and Home followed by process termination/relaunch. After a confirmed reset, a second Home/termination/relaunch restored 0 with cycle length 100. The test verifies SpringBoard in the foreground and the Home icon's existence before continuing; an earlier `isHittable` assertion was unsuitable for the Duo simulator's inactive display. This verifies simulator Home/process termination, not physical-device memory-pressure eviction.

## Build and tests

Environment: Xcode 27.1, iOS 27.1 SDK/runtime, arm64 Mac. Deployment target: iOS 17.0. The product uses Apple frameworks only and needs no REA/Node/Realm installation to build or run. iOS 17 itself was not runtime-tested.

| Check | Result | Local evidence |
| --- | --- | --- |
| Earlier unsigned arm64 iPhone build, before the latest naming/haptics scope | BUILD SUCCEEDED | `build/v1.1-device-final.log` |
| Earlier Release arm64 archive with the requested scheme/product/archive name | ARCHIVE SUCCEEDED; unsigned, before final icon | `build/v1.1-archive-named.log`; `build/AlBaqyat AlSalehat.xcarchive` |
| Final post-icon simulator build/install/launch | BUILD SUCCEEDED; installed retaining data; launched from the new icon | `build/v1.1-icon-simulator-build.log`; screenshots below |
| Post-icon Release archive | ARCHIVE SUCCEEDED; compiled icon and fallback PNGs verified; unsigned | `build/v1.1-archive-final-icon.log`; `build/Final/AlBaqyat AlSalehat.xcarchive`; `analysis/icon/final-archive-verification.json` |
| Original Icon Composer document and appearance exports | Completed in real UI; six 1024 x 1024 PNGs rendered and visually reviewed | `App/Resources/AppIcon.icon`; `analysis/icon/setup-status.json` |
| Earlier named/haptics unit suite including counting feedback | 36 passed, 0 failures | `build/v1.1-haptics-duo.log`, `build/AlBaqyat-v1.1-HapticsAndDuo.xcresult` |
| Latest renamed/haptics Duo UI regression run | 4 passed, 0 failures in 219.194 seconds; TEST SUCCEEDED | `build/v1.1-haptics-duo.log`, `build/AlBaqyat-v1.1-HapticsAndDuo.xcresult` |
| Dedicated iPad RTL reading, rotation and tasbih restoration UI | Passed at default text size (46.528 s) and largest accessibility size (41.794 s); both TEST SUCCEEDED | `build/v1.1-ipad-default.log`, `build/v1.1-ipad-AX5.log` |
| Reading, favorites, counter rotation/relaunch UI | Passed | `build/v1.1-all.log` |
| Search, original source sheet and accessible counter UI | Passed | `build/v1.1-all.log` |
| English/French selection, persisted language and missing-translation notice UI | Passed on the renamed/haptics build | `build/v1.1-haptics-duo.log` |
| Long Arabic image pagination and complete displayed text UI | Passed on the renamed/haptics build | `build/v1.1-haptics-duo.log` |
| Short image preview and real native PNG share sheet UI | Passed on outer; also passed on opened inner with largest accessibility text and dark appearance | `build/v1.1-haptics-duo.log`, `build/v1.1-inner-AX5.log` |
| Standalone tasbih Home/process termination/relaunch and explicit reset UI | Passed on the renamed/haptics build | `build/v1.1-haptics-duo.log`; included in the four-case run |
| Source translation export checks | 4 passed, as recorded in the content audit | `analysis/content/test_exporter.py`, `analysis/content/README.md` |
| Original bundle preservation after REA analysis | All 200 original regular-file hashes match | `analysis/rea/integrity-after-analysis.json` |
| Source-content validation | 608 categories, 887 entries; unchanged original database hash; 10,402 long source strings verified byte-for-byte | `analysis/content/validation.json` |

The 36 unit tests comprise 9 store/catalog tests, 8 image-rendering/export tests, 2 language-preference tests, 6 translation tests, 4 standalone tasbih persistence tests and 7 counting-feedback tests. They cover corrupt content/state protection, category-specific counters, exact translation coverage and round trips, regional language lookup/fallback, legacy state compatibility, complete pagination including long text/citations/combining marks, real PNG creation/cleanup, and count/goal/reset persistence.

The six original Duo UI cases passed across focused runs. After the naming/haptics changes, all 36 unit tests and the four affected sharing/language/standalone-persistence UI cases passed in one run; the dedicated iPad case also passed. Earlier failures are superseded by those focused successes, not erased. The initial image-sharing UI assertion expected an accessibility marker on the wrapper around a system activity controller. The actual native sheet was present, but that marker was not exposed. The corrected test checks the observed system `ActivityListView`, filename and PNG caption and passed on both displays. Earlier failed attempts remain in their logs. The original search-field accessibility issue was corrected and its affected flow passed. No exhaustive audit of every content record, interaction or VoiceOver sequence is claimed.

## Duo display and visual evidence

Duo testing uses the dedicated **Baqyat Dev** simulator: `8B4CE29C-6ADD-4D1F-A0F9-4D5A01853BA4`, device type `com.apple.CoreSimulator.SimDeviceType.iPhone-Duo`, runtime iOS 27.1 (24A94425).

Observed real simulator displays are outer 1398 × 2034, inner 2853 × 2007 and rotated inner 2007 × 2853 pixels. Open, closed and partially open postures were inspected. Earlier visual checks showed morning reading selection surviving outer → inner → outer transitions and a tasbih count of 3 surviving fold/rotation transitions. The layout uses current container dimensions/size classes, not hardcoded screenshot sizes. The native sidebar may remain hidden when unfolding from focused reading; the system sidebar control reveals it. On a fresh compact launch, the navigation container may show the library first; reopening the saved category restores the reading-card anchor and counts.

The original adaptive-layout screenshots remain at `analysis/visual/Baqyat-Outer-1398x2034.png`, `Baqyat-Outer-Reader.png` and `Baqyat-Inner-2853x2007.png`. These document the earlier Arabic layout. Current named-build image cards, language views, image previews and restored/reset tasbih screenshots are recorded in `analysis/visual/v1.1-named-attachments/manifest.json`, from the same successful 36-unit/four-UI run. The earlier multilingual and long-text export evidence remains in `analysis/visual/v1.1-all-attachments/manifest.json`. Final delivery images and their artifact IDs are supplied separately from the source ZIP.

On the opened Duo simulator, XCTest's generic application screenshot captured an inactive display as a black PNG even while accessibility assertions passed. Those black captures are not visual evidence of the app and must not be delivered as representative inner screenshots. Actual inner captures use the enumerated `primary-1` display. `analysis/simulator/README.md` records the initial environment setup and is historical; the application test results above supersede its preimplementation status.

## iPad and archive checkpoint

The dedicated **Baqyat iPad QA** device is iPad Pro 13-inch (M5, 12 GB), UDID `8CF63307-6B71-4C36-92A4-CFB1A190677E`, using installed iOS 27.0 because the 27.1 runtime rejected this device type before creation. Its UI test passed at default text size in 46.528 seconds and at the largest accessibility size in 41.794 seconds: Arabic right-hand sidebar geometry, portrait/landscape reading count, standalone 7/100, Home/process termination and restoration. Separate manual checks used native iPad compact-window/full-screen resizing and rotation, retaining tasbih progress from 7 to 8 and reader count 1/1; five actual screenshots record those checks. See `analysis/ipad/README.md`, `analysis/ipad/environment.json` and the attachment manifests for evidence and limits. These checks did not substitute simulator screen geometry for an app-window resize. The app permits one resizable scene; multiple simultaneous app instances are not implemented.

The previously verified archive is `build/AlBaqyat AlSalehat.xcarchive`, created with the **AlBaqyat AlSalehat** shared scheme. Archive `Name` and `SchemeName` both match exactly; its product is `Products/Applications/AlBaqyat AlSalehat.app`. The executable/product and localized names were inspected: Arabic `الباقيات الصالحات`, English/French `AlBaqyat AlSalehat`. The archive is arm64, version 1.1/build 2, with device families `[1, 2]`, empty signing identity/team, no embedded provisioning profile and no `_CodeSignature`. It supersedes the earlier archive under `build/Interim/`, whose scheme metadata retained the old name. That archive predates the final icon. The final post-icon archive at `build/Final/AlBaqyat AlSalehat.xcarchive` also succeeded, with exact archive/scheme/product names, arm64, version 1.1/build 2 and device families `[1, 2]`. Both iPhone and iPad primary icon names are `AppIcon`; the bundle contains compiled `Assets.car` and generated `AppIcon60x60@2x.png` / `AppIcon76x76@2x~ipad.png` fallback images. Signing identity/team remain empty, with no embedded profile or signature directory. Evidence: `build/v1.1-archive-final-icon.log` and `analysis/icon/final-archive-verification.json`. The initial sandboxed icon export failed with status 255; approved execution outside that sandbox completed without code changes. It remains an unsigned development handoff, not an installable IPA or App Store delivery.

## Original Icon Composer icon

Three original 1024 x 1024 SVG layers in `Design/Icon/Layers` were imported into one group and saved through the real **Icon Composer 27.1 (129)** interface as `App/Resources/AppIcon.icon`. After setting the automatic-gradient emerald fill (#075D50), the document was reopened and saved in the application. This is an editable Icon Composer source document, not a renamed image. The design is original; legacy app-icon PNGs were removed from the new app resources and retained only in local analysis evidence.

The UI export menu exposes All plus Default, Dark, Clear Light, Clear Dark, Tinted Light and Tinted Dark. Apple's app-bundled `ictool` rendered all six PNGs under `analysis/icon/exports/AlBaqyat-Icon-{Default,Dark,ClearLight,ClearDark,TintedLight,TintedDark}.png`. Each is 1024 x 1024; all were visually reviewed with the silhouette recognizable. The purple tint is a preview example chosen by the renderer; system/user tint can vary. The initial sandboxed renderer open failed; approved per-command execution succeeded without persistent security changes.

Explicit user authorization for agreement **EA1954, April 16, 2025** was received. On checking the application, the first-use agreement was already cleared, so no repeat Agree action occurred. The exact bundled text is `/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Resources/en.lproj/License.rtf`; [Apple's license index](https://www.apple.com/legal/sla/) is an official general index, not a verified direct link to that exact text. `analysis/icon/setup-status.json` records this distinction and the export hashes. Earlier iPad functional screenshots predate the final icon and are not refreshed Dock-icon evidence.

The final post-icon simulator build succeeded without warnings (`build/v1.1-icon-simulator-build.log`). It was installed on the dedicated Duo simulator while retaining its existing app data, then launched successfully (observed launch PID 82473) and opened from the new icon. Actual icon captures are `analysis/icon/exports/AlBaqyat-Icon-Installed-Duo-Home.png` (inner Home, 2853 x 2007) and `AlBaqyat-Icon-Installed-Duo.png` (outer Spotlight, 1398 x 2034). Accessibility reports the complete name `AlBaqyat AlSalehat`; the Home label uses normal system truncation. Final Arabic app screenshots were captured and reviewed at `analysis/visual/AlBaqyat-v1.1-Final-Duo-Outer.png` and `AlBaqyat-v1.1-Final-Duo-Inner.png`. This was focused simulator build/install/visual smoke verification after the icon change, not a rerun of the broader suites or a physical-device test.

## REA execution and content provenance

REA was actually installed and executed. `.tools/rea-cli --version` returned **6.8.0** (exit 0), using task-local official Node 24.22.2. Successful commands against `/Applications/Baqyat2.app/Wrapper/Baqyat2.app` included:

```sh
.tools/rea-cli inspect-artifact /Applications/Baqyat2.app/Wrapper/Baqyat2.app --detail summary --evidence_output analysis/rea/artifact-evidence.json --format json
.tools/rea-cli inspect-plist /Applications/Baqyat2.app/Wrapper/Baqyat2.app --format json
.tools/rea-cli inspect-asset-catalog /Applications/Baqyat2.app/Wrapper/Baqyat2.app --format json
.tools/rea-cli decode-interface-builder /Applications/Baqyat2.app/Wrapper/Baqyat2.app --format json
.tools/rea-cli inspect-macho /Applications/Baqyat2.app/Wrapper/Baqyat2.app --format json
```

REA inventoried 200 files/74 directories, identified legacy portrait-only/full-screen restrictions, read 137 asset metadata records, decoded relevant screen resources and identified arm64/encryption metadata. A selected-resource pass covered 16 UI documents beyond the first pass's 64-document limit. `analysis/rea/static-inspection-runs.json` records the successful exits; `analysis/rea/REPORT.md` documents official package acquisition, checksums and installation scope. No persistent MCP/security permission or optional reverse-engineering engine was installed. Native encrypted executable ranges were not decrypted, dumped or reconstructed; REA did not generate replacement source code.

Content extraction was separate: official compatible Realm tooling opened only a disposable copy of the bundled non-encrypted format-9 `Azkar.realm`. The source database SHA256 remains `f226dd1de2428b2bfd2e7cc82163235fe418f668424a9733dbdf3ef28e536b1d`. No original user-data container was accessed.

The runtime catalog includes **831 English and 832 French** full publisher-authored translations, plus all **608 category titles in each language**. Missing translations remain absent: **56 English, 55 French**. Ten malformed legacy presentation spans were repaired by a per-entry allowlist before display-tag removal; no words or punctuation were rewritten. All 2,879 translated body/title values have no remaining unreviewed angle-bracket residues. Exact raw source strings remain in the local audit. Current catalog SHA256: `dd0eced5005ae38cffe6e4d5f4db2461592e7686b54ce9fe8bdc565426b6af21`.

Five treasure categories and four exclusive entries were excluded; two fully empty source records were quarantined. There are 188 entries with no nonempty linked citation text and ten empty linked footnotes. The 38 groups with duplicate display text remain distinct to preserve original IDs and context. Eighteen multi-block recitations use the full narration to preserve dialogue/conditions. No religious text, missing translation, citation or recording was invented.

## Remaining gaps and release requirements

| Area | Current state | Still needed |
| --- | --- | --- |
| Audio | 213 retained entries name recordings; no recordings were present in the examined bundle, downloaded or shipped. Playback is not implemented. | Owner-provided licensed recordings, entry mapping and permitted use/distribution terms; then playback behavior and tests. |
| Translation completeness | All recovered English/French translations are integrated. Missing entries explicitly fall back to Arabic; additional notes/references remain Arabic. | Authentic missing 56 English/55 French translations and any requested translation of the remaining source notes. Existing recovered translations do not need to be supplied again. |
| Fonts/appearance parity | System fonts; size, diacritics and light/dark controls. Image sharing uses readable fixed colors. | Licensed font assets if the owner wants the legacy commercial fonts; optional custom text-color controls. |
| Original content gaps | Missing linked citation text, ten empty footnote links and two excluded empty records remain documented. | Owner/editorial review and authentic missing source material. |
| New icon | Original editable Icon Composer source, six reviewed appearances and final archive compilation complete. | Physical-device appearance remains untested. |
| Archive/device delivery | Final named post-icon unsigned archive verified. No signing, physical-device test, TestFlight or App Store upload. | Owner's team/provisioning and physical Duo/haptic verification for device distribution. |
| Migration/accessibility | Separate new-app progress; reading resume at card level. Accessible labels/largest text checked, not an exhaustive VoiceOver audit. | Explicit old-progress migration requirements and further device/accessibility audit before release. |

The source archive includes new maintainable code, authorized Arabic/English/French content, references/metadata and the newly authored SVG/Icon Composer artwork. These owner materials are not a grant of an open-source redistribution license. It excludes original executables, Realm snapshots/raw tables, third-party fonts/audio, tool installations and build products. See `NOTICE.md`.

## Reproduce and package

```sh
xcodebuild -project Baqyat.xcodeproj -scheme "AlBaqyat AlSalehat" -destination 'platform=iOS Simulator,id=YOUR_DEDICATED_SIMULATOR_UDID' -derivedDataPath build/VerificationDerivedData CODE_SIGNING_ALLOWED=NO test
python3 scripts/package_source.py --output-name "AlBaqyat AlSalehat-Source-Image-Sharing-Fix-2026-10-30.zip" --dry-run
python3 scripts/package_source.py --output-name "AlBaqyat AlSalehat-Source-Image-Sharing-Fix-2026-10-30.zip"
```

Use the checked-in Xcode project directly to preserve the user’s signing configuration. Do not run the project generator over an already customized project.

The packaging script uses a strict allowlist and verifies ZIP CRC plus every included source file's hash. Current source delivery uses `build/AlBaqyat AlSalehat-Source-Image-Sharing-Fix-2026-10-30.zip`, retaining earlier packages as historical artifacts. The unsigned post-icon archive is packaged separately. Packaging manifests record verified contents and hashes; returned Library IDs identify the delivered versions. This report records the remaining physical-device, content and audio limitations without treating the completed icon work as pending.
