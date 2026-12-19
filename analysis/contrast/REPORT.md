# Contrast and daily adhkar reset

The Library hero and Settings reading preview now remain distinct from the black page canvas. In dark mode, both use the system's opaque `secondarySystemGroupedBackground` and a one-point semantic separator border; increased contrast selects `opaqueSeparator`. Light mode retains the existing 7% teal tint and clear border. Hero titles and preview text explicitly use the primary foreground; secondary copy and adaptive accent labels retain their roles. The base canvas still uses the supported `modifyingTraits` API.

The hero's category/entry metadata uses a leading-aligned vertical layout at accessibility text sizes, including AX5, while normal text sizes retain the horizontal layout. Reading-preview wrapping, Arabic RTL, native Form row placement and responsive layout remain in place. Decorative badge/icon tint backgrounds and existing opaque Reader, Tasbih and Progress cards were outside this focused change.

## Daily reset behavior

- Adhkar counters share a persisted `adhkarDayStamp`. Its canonical Gregorian `yyyy-MM-dd` key uses the current local timezone, so changing the displayed calendar alone does not reset progress. A timezone or clock change that changes the local date starts a new adhkar day, in either date direction.
- A changed date clears only adhkar counters and updates the stamp. Standalone tasbih count and finite/unlimited goal, lifetime totals and daily history, favorites, settings, selected category and reading anchors remain intact.
- Legacy progress without a stamp adopts the first known local day without clearing its counts, persists that adoption, and resets on a subsequent date change.
- Refresh occurs during initialization, on becoming active, before adhkar increment/reset actions, and before standalone tasbih increments. An active-task timer uses the next local calendar-day boundary, accounting for 23/25-hour days, and cancels/recomputes when activity or schedule revision changes. Significant-time, timezone, calendar-day and locale notifications also refresh/restart scheduling, with all four delivered downstream on the main run loop.
- Stale counter reads return zero without mutating observed state during rendering. Mutations retain atomic persistence and the existing protection against overwriting unreadable saved progress.

## Final verification

`build/contrast-daily-clean-tests.log` records **47 unit tests passed, zero failures**, including seven new daily-reset methods. These cover same-day reload, multi-day reset with whole-state preservation for finite/unlimited tasbih, durable and idempotent midnight refresh, nonmutating stale reads, action-triggered rollover, timezone/calendar changes, 23/25-hour DST boundary calculations, and legacy adoption followed by next-day reset.

These are deterministic injected-clock model and persistence tests. They do **not** exercise an actual midnight UI event, OS notification delivery, SwiftUI foreground transitions or timer cancellation end to end. Physical-device midnight/eviction behavior was not tested in this change.

The final combined clean Debug build/test succeeded: **47 unit tests + 6 UI tests, 53 passed and zero failures**, confirmed by `build/ContrastDailyFinal.xcresult` and its `xcresulttool` summary. UI cases cover search/source/counter accessibility, English/French selection and fallback, short/long image sharing, and finite/unlimited tasbih background/process-termination/relaunch persistence. The earlier five-case contrast run also passed but is superseded by this combined result.

No Swift source warnings or deprecations occurred. Three visible App Intents metadata-tool warnings remain: metadata extraction skipped because the app/test products have no AppIntents framework dependency. The SDK still logs build-number parsing, debugger lookup and duplicate Apple accessibility-runtime-class diagnostics; no test failure resulted. No warning was suppressed. Target iOS 17 remains unchanged; runtime testing used Duo iOS 27.1 and iPadOS 27.0, not iOS 17 or physical hardware.

Final app visual checks passed on iPad in dark/light appearance, portrait/landscape, Arabic RTL and AX5 text size; on Duo, the hero and reading preview were checked on the closed outer and opened inner display. iPad text size was restored to Large. These are actual simulator captures. Image files are delivered separately in Library; local filenames:

Current simulator screenshots (Library downloads):

- [before-ipad-dark-home.png](https://chatgpt.com/api/library/files/libfile_570532f9f300819183c6d0376d35d6f8/download)
- [before-ipad-dark-preview.png](https://chatgpt.com/api/library/files/libfile_6de43c5355888191bee08810ac3cac41/download)
- [final-ipad-dark-home.png](https://chatgpt.com/api/library/files/libfile_75defc832d048191a355e8a8335fd11d/download)
- [final-ipad-dark-preview.png](https://chatgpt.com/api/library/files/libfile_bcc514f33c6081918c68d98a5f423ba0/download)
- [final-ipad-light-preview.png](https://chatgpt.com/api/library/files/libfile_f619ae4851a48191a67c50b166b756e6/download)
- [final-ipad-dark-AX5-home.png](https://chatgpt.com/api/library/files/libfile_a435c20824e8819195f7203242b83fbe/download)
- [final-ipad-dark-AX5-preview.png](https://chatgpt.com/api/library/files/libfile_fbb38d2fb2dc81919faa12e4c17e3ef1/download)
- [final-ipad-dark-landscape-home.png](https://chatgpt.com/api/library/files/libfile_4663e89af2d8819184a6b516149214ec/download)
- [final-duo-outer-dark-home.png](https://chatgpt.com/api/library/files/libfile_2acf7600f4c481919010703394fd57da/download)
- [final-duo-outer-dark-preview.png](https://chatgpt.com/api/library/files/libfile_8d0ad2c06e308191b6471af9cd520287/download)
- [final-duo-inner-dark-home.png](https://chatgpt.com/api/library/files/libfile_8bd9b8f4a808819183c499cc63278a73/download)
- [final-duo-inner-dark-preview.png](https://chatgpt.com/api/library/files/libfile_f29cac9c44588191baf38e9f018710d5/download)

SHA-256 comparison against 39 pre-change files confirmed exactly seven intended Swift files changed: app lifecycle, theme, Library, Settings, AppStore, UserState and AppStoreTests. Project/signing configuration, generator, Info.plist, catalog and icon files in that snapshot remain identical. Source package/report/screenshot delivery is separate from distribution: **no fresh archive or TestFlight upload was performed**. Version 1.1 (2) and the user’s signing setup remain unchanged.
