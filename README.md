# Lock In

A native SwiftUI companion for sustainable career preparation: Agentic AI, Security, System Design, Go/Open Source, and Career. Plans use week numbers; old dates are context, never overdue judgments.

This is a local preview for daily testing. It implements the complete plan → focus → log → review loop, with automated lifecycle tests and Mac/iOS compilation checks. Interactive device acceptance is still pending; see the [tester checklist](docs/TESTING.md) for the evidence and remaining checks. Follow-up work is organized in [milestones](https://github.com/Pablomm12/lock-in-app/milestones) and the [ordered sprint plan](docs/SPRINTS.md).

![Today screen with fictional starter tasks](docs/images/today.png)

The image is an offscreen SwiftUI render with synthetic data, not evidence of an interactive device test.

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

Start in **Today → Import your plan**, or **Settings → Choose Markdown / Paste a plan**. Preview the recognized tasks, confirm import, and choose any numbered week. Old dates never lock tasks or impose an overdue status.

- **Today:** five track rings, next task, weekly closing milestone, study target and focus timer.
- **Plan:** week/track filters, local checkmarks and read-only imported completions.
- **Progress:** XP, streak, seven-day activity chart and your study journal.
- **Settings:** Markdown import, weekly target, JSON export and confirmed local recovery.

Focus supports 15/25/45/60-minute sessions with pause, resume and restart persistence. A finished timer counts only when explicitly logged, once. Manual study logs accept 1–480 minutes and an optional task/note. Checkmarks and logs are separate: each unique completed task earns 20 XP, and each valid study minute earns 1 XP. See [progress semantics](docs/domain.md).

The [synthetic sample](Apple/Examples/SyntheticPlan.md) is safe for demos and bug reports:

```markdown
### W1 — Start small
- [ ] #agentic Build a tiny tool-calling demo
- [ ] #security Explain a sample threat model
- [ ] #sysdesign Sketch an upload queue
- [ ] #go Test a toy module
- [ ] #career Draft a fictional project summary
```

Imported files are read only. This version reads a snapshot and never writes into a vault; reimport to refresh it. State and the focus timer use atomic local JSON files, with no cloud account or external runtime dependency. Export your state to keep a backup. JSON restore, bookmark refresh, private GitHub import, Keychain credentials, SwiftData/CloudKit sync, widgets, notifications, App Intents, Live Activities and opportunities tracking have explicit backlog issues.

The Mac bundle and `swift run` may use different Application Support locations because the bundle is sandboxed. Use the same launch method when checking restart persistence. Exports contain plan text and study notes; keep personal exports private.

## Develop

Both Xcode targets compile `Sources/LockInApp` through a synchronized folder and link the repository's `LockInCore` package product. New shared app Swift files participate automatically. SwiftUI stays in the app; the core stays Foundation-only.

```sh
scripts/build-apple.sh all
# Only needed after changing the project specification:
scripts/generate-apple-project.sh
```

Regeneration uses **XcodeGen 2.48.0** (`brew install xcodegen` if that version is available; otherwise install the [2.48.0 release](https://github.com/yonaskolb/XcodeGen/releases/tag/2.48.0)). Commit `Apple/project.yml` and the generated project together. Build logs stay under ignored `artifacts/apple/`; DerivedData stays ignored. The generator is a development tool, not an app dependency. See [contributing](CONTRIBUTING.md), [architecture and JSON ADR](docs/ARCHITECTURE.md), and [imported skill inventory](docs/SKILLS.md).

Licensed under [MIT](LICENSE). Imported skill licenses remain in their own directories.
