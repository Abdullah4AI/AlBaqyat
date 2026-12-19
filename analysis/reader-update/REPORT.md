# Reader update

Three requested changes are implemented in the current source:

1. **Advance after completing a dhikr.** An accepted counter tap that reaches its finite target requests the next visible entry and saves that reading position. Partial counts, restored completed entries, resets and passive state changes do not trigger advance. The last entry does not wrap to the first. Reduce Motion disables the scrolling animation. This is driven directly by the count-action result, rather than observing arbitrary counter changes.
2. **Remove visible helper/promotional prose.** The Library hero, reassurance/instruction paragraphs and redundant captions were removed across Arabic, English and French, with empty containers removed as well. Functional labels, errors, translation-fallback status, original religious content, references, attribution and VoiceOver information remain. Font preview uses neutral characters and digits. See the [copy inventory and retained exceptions](removed-copy.md).
3. **Reduce reviewed repetitions within categories.** Nine explicit display choices retain whole original records at their original positions. The morning 100-count choice retains the existing four-formula record, including its own source and translations; it is not an automatic maximum-count rule or a claim that the alternative full narrations are identical. See the [source review, mappings and exclusions](duplicate-review.md) and [machine-readable evidence](duplicate-review.json).

| Category | Displayed entries before → after | Hidden occurrence → retained record |
|---|---:|---|
| الصباح | 28 → 26 | 95 → 493; 3001 → 2986 |
| المساء | 27 → 24 | 2983 → 494; 3027 → 98; 90 → 89 |
| الخروج من المنزل | 3 → 2 | 2996 → 23 |
| العين والحسد | 3 → 2 | 2998 → 309 |
| من السنة | 23 → 22 | 2917 → 2923 |
| دعاء الكرب | 6 → 5 | 3005 → 127 |

Table numbers are the existing `zekr-` record IDs. Different occasions, ordered steps, post-prayer count schemes, distinct surahs and uncertain variants remain separate. No religious text, count, source or translation was synthesized or reassigned.

All **887 original records in 608 categories** remain in the original catalog. Search and favorites retain exact original identities: they open a visible occurrence where available, otherwise an original-record reader with its own source, translations, counter and bookmark. Hidden saved reading anchors resolve only within their category. Existing counter values are neither transferred nor summed.

The catalog remains byte-identical to the pre-change snapshot: SHA256 `dd0eced5005ae38cffe6e4d5f4db2461592e7686b54ce9fe8bdc565426b6af21`. The independent review checked all nine mappings, their membership, source text/counts, ordering and projected totals. The wider content audit preserves ambiguous cases; it does not claim every possible semantic paraphrase has been eliminated.

## Verification

- A clean simulator app/test build succeeded. All **56 unit tests** passed, including nine new tests for completion-triggered advance, curated presentation, original access and state preservation.
- The first integrated UI run passed nine of ten scenarios. Its sole failure was the new position assertion treating Duo’s vertical navigation rail as a horizontal top bar. The recorded screen already showed the next entry at the correct reading position. The assertion now measures only horizontal overlapping navigation bars; no product scrolling fix was needed.
- Final Duo light run: **60 tests passed, zero failures** (56 unit + four UI). These cover completion and restored reading, all four tabs in Arabic/English/French, plus finite and unlimited tasbih through background, rotation, language changes and process termination/relaunch. Evidence: `build/ReaderDuoLightFinal.xcresult` and `build/reader-duo-light-final.log`.
- iPad dark at the largest accessibility text size passed reader advance/restoration and the three-language/four-tab smoke test. After fixing native tab labels that could remain mirrored when switching Arabic to English/French, the final copy/language test passed again and its 12 screenshots were captured; representative screens were visually checked. Selected-tab state remains outside the recreated tab-bar identity, while saved content/progress remains in the shared store. Evidence: `build/ReaderIPadAX5.xcresult` and `build/ReaderIPadCopyFinal.xcresult`.
- Across these runs, **11 distinct UI scenarios** passed, including last-entry/no-wrap, original hidden record search/favorite/source/count restoration, existing reading rotation, translation and short/long image-sharing checks. These are combined staged results, not a claim that all 11 ran together after the final tab-label change.
- There are **zero Swift source or deprecation warnings** in the clean and final builds. Each build log contains three existing App Intents metadata-tool warnings because these targets do not link AppIntents. SDK version parsing/runtime diagnostics also appear in Xcode output; no test failure is attributed to those diagnostics. Warnings were not suppressed.

All 19 protected resource/configuration/design/project/generator files match their pre-change hashes, including the catalog, Icon Composer sources, Info.plist and user’s signing project. Of 44 baseline files, 31 are unchanged and 13 app/test sources contain the intended edits. No project regeneration occurred. The iPad simulator’s text-size preference was returned to Large after testing. Machine-readable results, log hashes, screenshot hashes and file checks are in [verification.json](verification.json).

## Limits and delivery status

The review scanned 4,029 within-category record pairs and manually classified all 62 detected candidate pairs (78 category occurrences). It selected nine groups and retained different occasions, ordered actions and uncertain variants. This is a reviewed reader presentation, not a new corpus or fresh hadith-authentication claim. The full review lists the exclusions.

Verification used simulators: Duo on iOS 27.1 and iPad Pro 13-inch M5 on iOS 27.0. The deployment target remains iOS 17; that OS was not runtime-tested. Reduce Motion is handled in the scroll transaction, but a physical VoiceOver/Reduce Motion session and haptic feel remain untested. Prior content gaps remain: no licensed audio supplied and 56 English/55 French translations missing with explicit Arabic fallback.

This is a **local source update only**, still version 1.1 (2). No new distribution archive, TestFlight upload, App Review submission or production release was made. The source handoff excludes binaries, raw Realm data, tools and credentials; it includes authorized catalog material and editable original icon source under the existing NOTICE terms.

## Final screenshot attachments

Actual simulator captures: Duo in light appearance; iPad in dark appearance at the largest accessibility text size.

- [final-duo-light-ar-library.png](https://chatgpt.com/api/library/files/libfile_1aaf2a0492508191921cccd8cb99ad98/download)
- [final-duo-light-ar-tasbih.png](https://chatgpt.com/api/library/files/libfile_bd6bbfea48e08191aaa4cc84c7a6b33e/download)
- [final-duo-light-ar-settings.png](https://chatgpt.com/api/library/files/libfile_dd06a17c5c808191b375668ee195fb38/download)
- [final-ipad-AX5-dark-ar-library.png](https://chatgpt.com/api/library/files/libfile_e8ce27c09fe88191bdcc77033b4a9b2a/download)
- [final-ipad-AX5-dark-en-settings.png](https://chatgpt.com/api/library/files/libfile_eb75965808ec81919175e5c3a50b039a/download)
- [final-ipad-AX5-dark-fr-tasbih.png](https://chatgpt.com/api/library/files/libfile_f327eaa14a5c8191a42ed52e6fb2eeac/download)
