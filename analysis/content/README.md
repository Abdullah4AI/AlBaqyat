# Authorized Baqyat content recovery

Runtime deliverable: `../../App/Resources/catalog.json` (608 categories and 887 Arabic entries, with available English/French translations). The app needs only this JSON; Realm is a one-time analysis dependency, not a runtime app dependency.

The source is the owners' authorized bundled, non-encrypted `Azkar.realm` from Baqyat 4.0 (1), bundle ID `com.arabia-it.Azkar`. No user-container database was accessed. No religious text, citation, repetition target, hadith grade, translation or missing sentence was invented.

## Preservation and provenance

- Original path: `/Applications/Baqyat2.app/Wrapper/Baqyat2.app/Azkar.realm`.
- Original and untouched snapshot SHA-256: `f226dd1de2428b2bfd2e7cc82163235fe418f668424a9733dbdf3ef28e536b1d`.
- Read-only byte copy: `Azkar.source.realm`.
- Disposable format-upgrade copy: `Azkar.legacy-working.realm`.
- Original format: Realm file format 9, readable `T-DB` header. No encryption key or decryption was used.
- `raw-tables.json` preserves every source string verbatim, including custom formatting and reference tokens. Object links are represented by their original primary keys.
- 10,402 source strings longer than 20 UTF-8 bytes were each verified to occur byte-for-byte in the original database. The original and snapshot hashes were checked again after export.
- `schema.json` records the discovered data types and counts. `validation.json` records the runtime export counts, excluded rows, unresolved source-content gaps and final JSON fingerprint.

Source row counts: Category 613; Zekr 893; FootNote 788; Ghareeb 111; Hokm 893. Kenz and KenzCategory were empty and were not exported.

## Exclusions and exactness

The named treasure category and all descendants were excluded: category IDs 3104, 436, 3061, 3064 and 3065. Their four exclusive entry IDs 498, 2854, 2857 and 2858 were excluded. Shared entries remain in their other authorized categories. No treasure tab data is packaged.

Original rows 306 and 2969 contain no Arabic, English or French text. They are quarantined in the audit and omitted from the runtime catalog. The remaining category hierarchy is complete: 49 roots, 56 parent categories, 552 leaves, with no missing links or cycles.

Display conversion removes only the observed custom tags: numeric style tags, glossary link tags and footnote link tags. It preserves Arabic letters, diacritics, punctuation and substantive whitespace; CRLF becomes LF and outer whitespace is trimmed. HTML entities, if present, are decoded. Exact originals remain in the audit.

`text` retains the full source narration. `recitationText` uses the source publisher's single `<1>` highlighted block only. Eighteen entries contain multiple highlighted blocks, including dialogue or alternatives; those use `recitationText: null` so the UI falls back to the full narration and does not discard intervening conditions or speakers. All single-block selections have balanced source verse delimiters `{…}` and `﴿…﴾`. This is source-preserving extraction, not an independent theological assessment or completion of quoted scripture.

There are no literal backslash+n sequences in the decoded runtime text, source, notes or recitation fields. Their newlines are real U+000A characters. JSON serialization correctly displays them as escaped `\n`.

`source` joins exact linked source footnotes; `notes` joins original judgment, virtue, explanation and glossary text under newly authored descriptive UI headings. Structured fields are retained alongside these display strings. Repetition targets come directly from `RepeatNumber`, except the single reviewed evening correction documented below; no default target was inferred. Titles use the final source taxonomy component rather than newly composed religious titles.

`category.entryIDs` is the authoritative per-category sequence. Global entry order uses the first appearance in the source categories. Shared entries may have different order in another category, so the app should follow `entryIDs`. IDs are stable namespaced original keys (`category-137`, `zekr-3013`).

## Known original-content gaps

- 188 exported entries have no nonempty linked citation text in the source. No substitute citation was added.
- Ten links point to empty original footnote rows; affected entry/footnote IDs are recorded in `validation.json`.
- 38 groups have exactly duplicate display text under distinct original IDs. They remain separate to preserve references, categories and context.
- Runtime catalog includes all 831 available English translations and 832 French translations, plus English/French titles for all 608 categories. The 56 missing English and 55 missing French translations stay absent; no machine translation or Arabic substitution is supplied as a translation. The original full translations remain verbatim in the raw audit.
- 213 retained entries contain audio filenames. No audio files were present in the examined bundle, and no remote recording was downloaded or rights assumed. No external media URL, font or image is included in the runtime JSON.
- Publisher judgments are preserved as source data and have not been independently reassessed.

## Reviewed evening repetition correction

The evening entry `zekr-3024` in `category-141` originally has `RepeatNumber: 1`, while its own preserved Arabic narration explicitly says `سَبْعَ مَرَّاتٍ`. Its separate morning counterpart `zekr-3000` already has count 7. The runtime evening `targetCount` is therefore corrected to 7. Only this ID is overridden; the exporter verifies its original count, evening-only category and exact source phrase before applying the correction. It does not infer counts from other text.

The original Realm, raw tables, narration, citation, publisher judgment, translations and all record/category IDs remain unchanged. `recitationBlockCount: 1` describes one highlighted text block and remains 1. Catalog provenance and `validation.json` record the original and corrected counts. Existing saved evening progress stays under the same key: one completed repetition becomes 1/7, and six further taps reach completion. Favorites, reading anchors, morning progress, preferences and historical totals are not migrated or reset by this correction.

The focused exporter tests verify that this is the only repetition metadata difference across all 887 entries and reject changed source context. Existing translation checks remain in place.

## Translation integration

`translations` is an optional language-code dictionary on entries and categories. Entry values contain the complete source-authored translated narration. They are not cut down to highlighted snippets because original translated markup sometimes has unmatched style tags. Known numeric/glossary/reference display tags are removed in full-text display exactly as for Arabic. Ten verified malformed presentation spans are repaired by an explicit per-entry allowlist before tag removal. Every original span, replacement span and reason is recorded in `validation.json`; the exact raw source remains in `raw-tables.json`. No words or punctuation were rewritten.

| Entries / language | Verified source presentation anomaly |
|---|---|
| 2513 English | `<<1>4>` duplicates an opening bracket and omits the opening bracket of the paired `<4>` name tag |
| 143 French | `4>Anas</4>` omits the name tag's opening bracket |
| 501, 502 English | Footnote tokens `F346>` / `F347>` omit the opening bracket; IDs match the original Arabic citations |
| 2678 English | Final `<F2501` omits its closing bracket; ID matches the original Arabic citation |
| 484, 485 French | Extra `>` between `</7>` and `<F87>` |
| 2811 English; 2777, 2810 French | Extra `>` between `</1>` and the original footnote token |

The focused read-only `test_exporter.py` checks that exactly these ten display values changed, that changes only delete the verified leftover tag tokens (plus the resulting trailing space for 501, under the existing outer-whitespace rule), that every repaired footnote exists and matches its Arabic reference, and that all 2,879 translated body/title values are free of unreviewed angle-bracket residues. Its four tests pass. Content counts, exclusions, IDs and source hashes remain unchanged.

Model APIs in `App/Models/Catalog.swift`:

- `DhikrEntry.translatedText(for: String) -> String?`: accepts base/region codes such as `en`, `en-US`, `fr_FR`; returns nil for Arabic, unsupported languages, missing or empty translations. The original Arabic `readingText` remains separate.
- `DhikrCategory.title(for: String) -> String`: looks up translated category title and otherwise returns its original Arabic title.
- Both initializers append `translations: [String: String]? = nil`, preserving existing callers and older catalog decoding.
- `Catalog.search` checks Arabic and available translations using existing accent/diacritic-insensitive search normalization. It never modifies stored/displayed text.

`Tests/TranslationTests.swift` verifies legacy decoding, regional language codes, missing-language behavior, lossless text round-trip, multilingual search, preserved category order and actual recovered coverage. Category IDs, entry IDs, exclusions and authored order remain unchanged. The sole repetition metadata correction is documented above.

## Tooling and reproduction

Official `realm@20.2.0` was initially inspected/installed locally, but correctly rejected format 9. Official `realm@12.5.1` was then selected because its documented Core 13 compatibility reads/upgrades non-synced formats 5 and later. Only the copied working file was upgraded. [Official Realm changelog](https://github.com/realm/realm-js/blob/main/CHANGELOG.md)

Both installations used npm's official registry with `--ignore-scripts --omit=optional --no-audit --no-fund` and the task-local npm cache. In particular, the analytics postinstall was not run. The package's documented native prebuild was fetched manually from `https://static.realm.io/realm-js-prebuilds/12.5.1/realm-v12.5.1-napi-v6-darwin-arm64.tar.gz`. No target file was uploaded and no sync configuration or account was created. Realm is Apache-2.0 licensed; package lockfiles and included notices remain with analysis tooling.

Node used: task-local official Node 24.22.2, supplied by the REA setup task. Source-database read/export remains local; the app has no Realm dependency.

To repeat the export from the prepared working copy:

```sh
.tools/node-v24.22.2-darwin-arm64/bin/node analysis/content/export_raw.cjs
/usr/bin/python3 analysis/content/make_catalog.py
/usr/bin/python3 analysis/content/test_exporter.py -v
```

Run from the task root. The export scripts never open the original database with Realm and do not modify original app files. `export_raw.cjs` opens only `Azkar.legacy-working.realm` read-only. `make_catalog.py` verifies original hashes and byte content, then writes the runtime JSON and validation report.

Content task completed without a remaining extraction blocker. Simulator behavior, UI rendering, accessibility and physical-device validation belong to the parent implementation task.
