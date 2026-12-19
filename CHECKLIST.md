# Reliability checklist

Each item runs only when its condition matches the task's diff. An item records the incident or reason it exists. Add an item when the same failure appears in two or more tasks. Remove one when it stops catching anything.

The manager reads the YAML block below from the base branch. `when_paths` matches changed files with glob patterns (the same loose matching as `sensitive_paths`); `when_diff` matches added or removed lines with a regular expression; `when_added` matches the path of an added file. Any one condition is enough. Items run in the heavy stage. `mode: enforce` blocks a merge; an item without a mode only records what it would have blocked.

```yaml
items:
  - id: project-lists-every-file
    mode: enforce
    when_paths: ["Baqyat.xcodeproj/**"]
    when_added: "\\.swift$"
    check: "Every Swift file under App/, Tests/ and UITests/ is compiled by its target."
    run: scripts/orchestrator/project-lists-sources.sh
    origin: "The project names its files one by one. A new file it does not name is never compiled, so its tests never run. Setup, 19 December 2026."

  - id: no-new-suppressions
    mode: enforce
    when_paths: ["**"]
    check: "The change adds no comment that silences the secret scanner, the linter or static analysis; such a line needs the owner's approval."
    run: "added=$(git diff --text --no-ext-diff --no-textconv --no-color --output-indicator-new='>' \"$BASE\" \"$HEAD\") && ! printf '%s\\n' \"$added\" | grep -inE '^>.*(gitleaks:allow|swiftlint:disable|nosem)'"
    origin: "A scanner that a single comment can switch off judges nothing. Carried over from Awqati at setup, 19 December 2026."

  - id: search-and-count
    when_paths: ["App/Models/Catalog.swift", "App/Features/LibraryView.swift", "App/Features/ReaderView.swift"]
    check: "On a device: searching finds a dhikr, opening it shows its source, and its counter counts."
    run: xcodebuild test -project Baqyat.xcodeproj -scheme Baqyat -destination "platform=iOS Simulator,id=$SIM" -derivedDataPath "$DERIVED" -only-testing:BaqyatUITests/BaqyatUITests/testSearchSourceAndAccessibleCounter -resultBundlePath "$ARTIFACTS/search-and-count.xcresult"
    origin: "The unit tests cannot reach the screens. A UI test takes about two minutes, so only the ones that match a change run. Setup, 19 December 2026; enforce it once it has passed in five tasks."

  - id: tasbih-survives-relaunch
    when_paths: ["App/BaqyatApp.swift", "App/Features/TasbihView.swift", "App/Models/AppStore.swift", "App/Models/UserState.swift"]
    check: "On a device: the tasbih's count and goal are still there after the app is closed and opened again."
    run: xcodebuild test -project Baqyat.xcodeproj -scheme Baqyat -destination "platform=iOS Simulator,id=$SIM" -derivedDataPath "$DERIVED" -only-testing:BaqyatUITests/TasbihPersistenceUITests -resultBundlePath "$ARTIFACTS/tasbih.xcresult"
    origin: "Losing a count is the worst thing this app can do to a user. Setup, 19 December 2026; enforce it once it has passed in five tasks."
```
