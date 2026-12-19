# Local build

Requires Xcode 27.1 or newer to test iPhone Duo. Deployment target is iOS 17.0; building with the installed iOS 27.1 SDK enables modern Duo adaptation. No external Swift package or global project generator is required.

```bash
xcodebuild -project Baqyat.xcodeproj -scheme 'AlBaqyat AlSalehat' \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=NO build
```

Open `Baqyat.xcodeproj` and select the shared **AlBaqyat AlSalehat** scheme. The **Baqyat** alias remains for existing test commands; the Swift module remains `Baqyat`. The source generator includes `App/**/*.swift`, non-Swift resources under `App/Resources`, `Tests/**/*.swift`, and `UITests/**/*.swift`. It treats asset catalogs and Icon Composer `.icon` documents as whole resources. The current project contains the user’s Xcode signing changes. Do not run the generator or `script/build.sh` without first reconciling those changes: both can replace project settings. Use Xcode or direct `xcodebuild` commands for this checkout.

Use only a dedicated simulator for test runs:

```bash
xcrun simctl list devices available
xcodebuild -project Baqyat.xcodeproj -scheme 'AlBaqyat AlSalehat' \
  -destination 'platform=iOS Simulator,id=SIMULATOR_UDID' \
  -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=NO test
xcrun simctl install SIMULATOR_UDID 'build/DerivedData/Build/Products/Debug-iphonesimulator/AlBaqyat AlSalehat.app'
xcrun simctl launch SIMULATOR_UDID ai.abdullah4.baqyat.redevelopment
```

The current app and test targets define no App Intents or App Shortcuts and ship no intent metadata. `LM_SKIP_METADATA_EXTRACTION=YES` skips that inapplicable build task without filtering compiler or processor warnings. Before adding an App Intent, App Shortcuts provider, or dependency that contributes intent metadata, remove this setting or set it to `NO` on the affected targets and verify the generated `Metadata.appintents` output. The generator keeps the same setting; it was not executed to make this change.

Targets: `Baqyat`, `BaqyatTests`, `BaqyatUITests`. Simulator builds disable code signing. The existing project uses the user-selected team `9QJT6B4JKB` and automatic signing; this task preserved those settings. Do not generate new signing resources to run simulator checks. This project has a distinct development bundle identifier and does not replace the installed original app. No upload or publishing action is part of the build scripts.

Create an unsigned archive with the requested product and archive name:

```bash
xcodebuild -project Baqyat.xcodeproj -scheme 'AlBaqyat AlSalehat' \
  -configuration Release -destination 'generic/platform=iOS' \
  -archivePath 'build/AlBaqyat AlSalehat.xcarchive' \
  -derivedDataPath build/ArchiveDerivedData CODE_SIGNING_ALLOWED=NO archive
```

An unsigned archive is a development handoff, not a ready-to-install IPA. Check `verification.md` for the actual archive path, tested features and icon verification evidence.
