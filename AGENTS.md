# Working on AlBaqyat AlSalehat (for orchestrator employees)

AlBaqyat AlSalehat (الباقيات الصالحات) is a dhikr app for iPhone and iPad: a library of adhkar with counters, a tasbih, daily progress, and sharing as images. It is written in SwiftUI for iOS 17 and later, in Arabic, English and French, and Arabic is the first language. Read this file before you start; your assignment says what to change and where you may write.

## Rules that are not negotiable

- **The religious texts are not yours to write.** `App/Resources/catalog.json` holds the publisher's texts, translations, references and counts. Never change, correct, complete, translate or invent any of them, not even one vowel mark, in that file, in code or in a test. A test that needs a text uses plain everyday words (`نص اختبار`), or reads the shipped catalog.
- **Write only inside your assignment's write scope.** Writes outside it are blocked, and an out-of-scope diff fails the task.
- **Do not touch sensitive paths:** `App/Resources/catalog.json`, `NOTICE.md`, `Config/Info.plist`, `*.entitlements`, `scripts/generate_project.py`, `script/`, `orchestrator.yaml`, `AGENTS.md`, `REVIEW.md`, `CHECKLIST.md`, `scripts/orchestrator/`, the scanners' settings (`.gitleaks.toml`, `.gitleaksignore`, `.swiftlint.yml`, `.semgrep*`), `.gitattributes`, `.gitignore`. Never change signing, team, bundle identifiers, or the version and build numbers.
- **Never run `scripts/generate_project.py` or `script/build.sh`.** They write a new project file over the one that holds the owner's signing.
- **Never silence a check.** A line with `gitleaks:allow`, `swiftlint:disable` or `nosemgrep` fails an enforced check and waits for the owner.
- **Developers do not edit tests**, except a test file the task names in the developer's write scope, where only the existing tests that pin what the task changes are updated (none added or removed). QA engineers do not edit production code. Test folders: `Tests/`, `UITests/`.
- **Do not commit, push, rebase, or switch branches.** Leave your changes in the worktree. The manager reviews the diff and makes the commit.
- **No network calls, new dependencies, or secrets.** The app works offline and keeps everything on the device.
- Your claims are checked. The manager reruns the build and tests itself, so report failures honestly.

## Map

| Path | What lives there |
| --- | --- |
| `App/BaqyatApp.swift`, `App/AppRootView.swift` | Launch, the day-change schedule, the four tabs. |
| `App/Models/AppStore.swift` | All state and every action on it: counters, tasbih, favorites, the daily reset, saving. Views hold no state of their own that must survive. |
| `App/Models/UserState.swift` | What is saved, as JSON, in Application Support (`Baqyat/progress.json`). |
| `App/Models/Catalog.swift` | Loads and checks the catalog, decides which records a category shows, splits two records into parts, and searches (`search`, `searchKey`). |
| `App/Models/AppLanguage.swift` | The three languages, `text(ar, en, fr)`, and the shared text. |
| `App/Models/DhikrImageRenderer.swift` | Lays a dhikr out on image pages and exports PNG files. |
| `App/Features/` | The screens: library, reader, tasbih, progress, settings, image sharing. |
| `App/Components/` | Colours, the category icon, the count badge, haptics. |
| `Tests/` | Unit tests, XCTest, target `BaqyatTests`. |
| `UITests/` | UI tests, XCTest, target `BaqyatUITests`. |

## Build and test

Your assignment gives you your own simulator's id and the exact commands a checker allows. The command runner refuses any command that holds a shell variable, so write every value out:

- `xcodebuild` comes first, then its action (`build`, `build-for-testing`, `test` or `test-without-building`), then options exactly as `xcodebuild -help` spells them.
- Always pass `-derivedDataPath .derived`, a folder inside your worktree that is never committed.
- Tests run only on your own simulator, written as `-destination "platform=iOS Simulator,id=SIMULATOR_ID"` with your simulator's id from your assignment in place of `SIMULATOR_ID`. Never use another simulator's id.
- No `$` anywhere in a command. One pipe at most, into `tail -n N`, `head -n N` or `grep`; a `|` inside quotes counts as a pipe too. No `;`, `&&`, `$(...)` or redirection to a file.

```sh
xcodebuild build -project Baqyat.xcodeproj -scheme Baqyat -destination "platform=iOS Simulator,id=SIMULATOR_ID" -derivedDataPath .derived
xcodebuild test -project Baqyat.xcodeproj -scheme Baqyat -destination "platform=iOS Simulator,id=SIMULATOR_ID" -derivedDataPath .derived -only-testing:BaqyatTests 2>&1 | tail -n 60
# One class only:
xcodebuild test -project Baqyat.xcodeproj -scheme Baqyat -destination "platform=iOS Simulator,id=SIMULATOR_ID" -derivedDataPath .derived -only-testing:BaqyatTests/AppStoreTests 2>&1 | tail -n 60
# In Arabic with the Saudi region, where the device's digits and calendar differ:
xcodebuild test -project Baqyat.xcodeproj -scheme Baqyat -destination "platform=iOS Simulator,id=SIMULATOR_ID" -derivedDataPath .derived -only-testing:BaqyatTests -testLanguage ar -testRegion SA 2>&1 | tail -n 60
```

At setup (19 December 2026) the app built with no warnings and all 81 unit tests passed, in English and in Arabic. A build takes about 10 seconds and the unit tests about a minute.

The project names its files one by one. A new Swift file is compiled only once `Baqyat.xcodeproj/project.pbxproj` names it: a file reference, its place in a group, a build file, and its place in the target's Sources. If the project file is outside your scope, add code to existing files instead.

## Conventions

- **Every text a user reads exists in Arabic, English and French,** through `language.text(ar, en, fr)`, accessibility labels and hints included. There is no strings file. Arabic counts follow Arabic grammar: ذكر واحد, ذكران, ٣ أذكار, ١١ ذكرًا, ١٠٠ ذكر.
- **The app's language is the user's choice in Settings,** not the device's. Write a number for a screen with `.number.locale(language.locale)`; a few older lines use `.formatted()`, which follows the device. Leave those unless your task names them.
- **Saved progress must always open.** A new field of `UserState` is read with `decodeIfPresent` and a default, because files saved by earlier versions lack it. A file that cannot be read is never written over.
- **Reading the state never changes it.** `count(for:)` runs while SwiftUI draws. Changes happen in the store's actions, which save at once.
- **Counters reset when the day changes** in the device's time zone, by the Gregorian date, whatever calendar the device shows. The tasbih, favorites, totals and settings never reset.
- Tests use fixed instants and an explicit time zone, through the store's `now` and `calendar`, and a temporary folder for saved files.
- Keep diffs small and focused; do not reformat code you did not change.

## Your final message (the handoff)

End with these four short sections. The manager files them in your report as your own account:

1. **Summary:** what you changed and why, in two or three sentences.
2. **Assumptions:** anything you decided without being told.
3. **Not done:** anything in the assignment you did not finish.
4. **Open questions:** anything the next person should decide.
