# Lock In

A native SwiftUI companion for sustainable career preparation: Agentic AI, Security, System Design, Go/Open Source, and Career. Plans use week numbers; old dates are context, never overdue judgments.

This is an early development baseline. The Apple delivery project currently opens the shared placeholder app. The core parser, storage, progress calculations, and focus timer are available; the daily practice UI is being integrated separately under [the contract](docs/CONTRACT.md). Passing platform builds verifies packaging, not completion of those flows. See the [ordered sprint plan](docs/SPRINTS.md) and [tester checklist](docs/TESTING.md).

## Run on Mac

Install Xcode 16+ with Swift 6 and finish its first-launch setup. The deployment targets are macOS 14+ and iOS 17+; local delivery was validated with Xcode 27.2. From the repository root:

```sh
swift test
swift run LockIn
```

For the native app bundle, open `Apple/LockIn.xcodeproj`, choose **LockIn-macOS → My Mac**, and run. The committed project needs no XcodeGen installation. To build an unsigned bundle from the terminal:

```sh
scripts/build-apple.sh macos
open DerivedData/apple-macos/Build/Products/Debug/LockIn.app
```

## Run on an iPhone Simulator

In Xcode Settings → Components, install an iOS Simulator runtime. Open `Apple/LockIn.xcodeproj`, select **LockIn-iOS**, select an available iPhone simulator, and run. No developer account or team is needed for the simulator.

Or, from the repository root:

```sh
scripts/run-iphone-simulator.sh
```

The script builds the simulator app, reuses an available booted iPhone or boots one, installs, and launches it. Set `SIMULATOR_UDID` to choose a particular available iPhone. `scripts/build-apple.sh ios` only builds for a generic iOS Simulator; it does not boot or test a device. Physical-device installation, TestFlight, notarization, and App Store distribution require separate signing setup and are outside this baseline.

## Local-first v1

The first usable milestone is a local loop: import a Markdown file or pasted plan, choose a week, check off a task, record focused time, inspect progress, export local state, and retain it after restart. These are acceptance criteria until their implementation and manual checks land. The [synthetic sample](Apple/Examples/SyntheticPlan.md) is safe for demos and bug reports:

```markdown
### W1 — Start small
- [ ] #agentic Build a tiny tool-calling demo
- [ ] #security Explain a sample threat model
- [ ] #sysdesign Sketch an upload queue
- [ ] #go Test a toy module
- [ ] #career Draft a fictional project summary
```

Imported files are read only; the app must never write into a vault. v1 uses versioned atomic local JSON, with no cloud account or external runtime dependency. Folder bookmark refresh, private GitHub import, Keychain credentials, SwiftData/CloudKit sync, widgets, notifications, App Intents, and Live Activities are future milestones, not bundled placeholder features. Local state is not yet a sync or backup service; export and retain a copy once that UI is available.

## Develop

Both Xcode targets compile `Sources/LockInApp` through a synchronized folder and link the repository's `LockInCore` package product. New shared app Swift files participate automatically. SwiftUI stays in the app; the core stays Foundation-only.

```sh
scripts/build-apple.sh all
# Only needed after changing the project specification:
scripts/generate-apple-project.sh
```

Regeneration uses **XcodeGen 2.48.0** (`brew install xcodegen` if that version is available; otherwise install the [2.48.0 release](https://github.com/yonaskolb/XcodeGen/releases/tag/2.48.0)). Commit `Apple/project.yml` and the generated project together. Build logs stay under ignored `artifacts/apple/`; DerivedData stays ignored. The generator is a development tool, not an app dependency. See [contributing](CONTRIBUTING.md), [architecture and JSON ADR](docs/ARCHITECTURE.md), and [imported skill inventory](docs/SKILLS.md).

Licensed under [MIT](LICENSE). Imported skill licenses remain in their own directories.
