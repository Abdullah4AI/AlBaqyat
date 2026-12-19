# Image sharing and Photos save correction — 2026-10-30

The image preview and exported PNG now show the selected complete Arabic dhikr directly below its title. Native **Save Image** is available, and saving to the dedicated simulator Photos library was verified.

## Confirmed findings and changes

The original generated PNG contained the actual Arabic text, but also painted `النص العربي` twice: once in the image header and once before the Arabic body. This was redundant renderer composition, not a demonstrated replacement of the selected content. Both labels and their reserved header space were removed. Original Arabic, translations, references and attribution remain unchanged; long content retains consecutive Core Text ranges and numbered pages.

The old activity controller received plain PNG file URLs. The new activity source declares and supplies `UIImage` consistently, loads each full-resolution image only when requested, and provides a bounded thumbnail and the selected dhikr title. Apple explicitly documents UIImage as an input for the native save activity. [Apple Save to Camera Roll documentation](https://developer.apple.com/documentation/uikit/uiactivity/activitytype-swift.struct/savetocameraroll).

The app now includes localized `NSPhotoLibraryAddUsageDescription` values for Arabic, English and French. It does not request reading/full-library access, invoke direct PhotoKit saving or save automatically. The system requests permission only after the user selects Save Image. Denial keeps the image preview and offers a localized failure message; sharing can be reopened and cancelled. The dedicated iPhone's permission evidence contains only PhotosAdd, with denied and allowed states observed. [Apple add-only usage description](https://developer.apple.com/documentation/bundleresources/information-property-list/nsphotolibraryaddusagedescription).

Each native sharing session and its lazy activity items retain their own export directory until the last consumer releases it. Changing a preview cannot delete another active share's files. The request identity includes the selected entry, title, language and dimensions; cancelled or superseded export results/errors cannot replace current state. Active sharing retains its captured title and images.

## Validation

- Clean simulator app/test build succeeded. Final regression tests: **60 unit tests passed**, including 12 image-sharing tests covering exact source/translation text, full pagination, real PNG dimensions/data, distinct selected entries, UIImage payloads and export-file lifetime.
- Native Save Image, repeated open/dismiss/save, and switching to another dhikr in the same process passed on **iPhone 18 Pro (iOS 27.0), Duo outer (iOS 27.1), and iPad Pro 13-inch M5 (iOS 27.0)**.
- Duo inner was opened through Device Hub. Its actual 2853×2007 preview contained the selected Ayat al-Kursi and source; the native sheet visibly offered Save Image. The sheet was cancelled and the simulator returned to closed state.
- The long real record `zekr-2860` spans **four portrait pages**. The UI test traversed every page, compared the joined preview with the original full Arabic, and verified the native action says **Save 4 Images**, including all pages rather than only the selected preview page. Portrait/story long-text unit tests also passed.
- The new dedicated iPhone started with six stock simulator photos. An allowed save produced a seventh asset; denying a later save kept seven; the final allowed save produced eight. Both added files are actual **1080×1350 PNGs**. The first saved PNG and renderer output have **zero differing decoded RGB pixels across 1,458,000 pixels**, including the Arabic brand, reference and attribution footer.
- The explicit denial UI case passed: fresh add-only prompt, Don't Allow, no added photo, readable failure state, correct preview retained, share reopen/cancel. No broader permission was granted.
- Final build logs contain **zero Swift/source/deprecation warnings**. Remaining warnings are the existing App Intents metadata-tool message (counts vary with rebuilt targets). No warnings were suppressed.

Result bundles and complete log/hash metadata are listed in [verification.json](verification.json). Focused final runs were used after each change; this is not a claim that every historical UI suite was rerun. Initial test-only failures for Duo's collapsed toolbar and denial-state expectations were resolved and their focused cases passed. An intermediate weak-reference test warning was removed before final verification.

## Preservation and limits

Eight app/configuration/test files changed. The original catalog, Icon Composer sources, project/schemes, generator, persistence, haptics, reader auto-scroll, duplicate selections, settings and other screens match the pre-change hashes. Info.plist and its three localization files changed only to declare the Photos-add purpose; the user's signing settings were preserved. The package adds this report/evidence and updated handoff documentation.

Testing used simulators, not physical iPhones/iPads; iOS17 remains the supported deployment target but was not runtime-tested. The app does not eagerly hold an array of all full-resolution images, but UIKit controls memory after requesting images; a pathological500-page share was not stress-tested. Existing missing audio/partial translation limitations remain as previously documented.

This update is source-only, still **1.1 (2)**. No new archive, TestFlight upload, App Review submission or production release was made.

## Actual image evidence

- [AlBaqyat-Native-Photos-Saved.PNG](https://chatgpt.com/api/library/files/libfile_95c7559678d88191b46e68d4c3d7ac80/download)
- [AlBaqyat-Iphone-Save-Image.png](https://chatgpt.com/api/library/files/libfile_9ef34743929481918693354e2733143b/download)
- [AlBaqyat-Duo-Save-Image.png](https://chatgpt.com/api/library/files/libfile_b471ba56410c8191bf531b6f3c1923ef/download)
- [AlBaqyat-Duo-Inner-Save-Image.png](https://chatgpt.com/api/library/files/libfile_72347712021481918bb11f4fb840fc62/download)
- [AlBaqyat-Ipad-Save-Image.png](https://chatgpt.com/api/library/files/libfile_91def0ed11248191a31bb0fb417bffa7/download)
- [AlBaqyat-Photos-Denied-Handled.png](https://chatgpt.com/api/library/files/libfile_f17a79d0f3a88191a63031aa15e0d126/download)
- [AlBaqyat-Share-Fixed-French.png](https://chatgpt.com/api/library/files/libfile_a5428c811a008191b4b644cc92974583/download)
- [AlBaqyat-Share-Long-Page1.png](https://chatgpt.com/api/library/files/libfile_f1428d113bf88191be5f9a377d6c3b5e/download)
- [AlBaqyat-Share-Long-Page4.png](https://chatgpt.com/api/library/files/libfile_011326330a24819196d88dd2343bfac0/download)
- [AlBaqyat-Save-All-Four-Images.png](https://chatgpt.com/api/library/files/libfile_7f9c936e4e248191aa9b952840b68f07/download)
