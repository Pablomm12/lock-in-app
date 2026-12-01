# Lock In

A native SwiftUI companion for sustainable career preparation: Agentic AI, Security, System Design, Go/Open Source, and Career. Its Paper/Night pixel terminal uses monospaced readouts, original pixel graphics and segmented meters. Plans use week numbers; old dates are context, never overdue judgments.

This is a local preview for daily testing. It implements the complete plan → focus → log → review loop, with automated lifecycle tests and Mac/iOS compilation checks. The [alpha.2 source preview](https://github.com/Pablomm12/lock-in-app/releases/tag/v0.1.0-alpha.2) includes reviewed source reconnect and backup restore; current main additionally includes the [manual career pipeline](docs/opportunities.md). See [current delivery evidence](docs/team/STATE.md). Interactive device acceptance is still pending; see the [phone-testing handoff](docs/PHONE-TESTING.md) and [tester checklist](docs/TESTING.md). Follow-up work is organized in [milestones](https://github.com/Pablomm12/lock-in-app/milestones) and the [ordered sprint plan](docs/SPRINTS.md).

![Paper terminal Today screen with fictional starter tasks](docs/images/today.png)

The image is an offscreen SwiftUI render with synthetic data, not evidence of an interactive device test. [View the Night appearance](docs/images/today-night.png).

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

## Run on your iPhone

Follow the [physical-phone guide](docs/PHONE-TESTING.md): open `Apple/LockIn.xcodeproj`, choose **LockIn-iOS**, select the intended signing **Team** and your **iPhone**, complete Trust/Developer Mode or a specific device-support prompt if needed, then **Product → Run**. Keep personal signing changes in a disposable local checkout and test with the synthetic fixture first.

The unsigned physical iOS build is reproducible without a signing team:

```sh
scripts/build-apple.sh ios-device
```

The current career source also passed this unsigned arm64/iPhoneOS build with minimum iOS 17.0; the phone guide retains its earlier proof baseline. One physical phone was discoverable, but no usable signing identity/profile or team was verified. CoreDevice and Simulator component mismatches remain documented; no successful component setup, signing, installation or interactive phone test is claimed. Simulator repair is not automatically a prerequisite for the physical-phone path.

## Run on an iPhone Simulator

In Xcode Settings → Components, install an iOS Simulator runtime. Open `Apple/LockIn.xcodeproj`, select **LockIn-iOS**, select an available iPhone simulator, and run. No developer account or team is needed for the simulator.

Or, from the repository root:

```sh
scripts/run-iphone-simulator.sh
```

The script builds the simulator app, reuses an available booted iPhone or boots one, installs, and launches it. Set `SIMULATOR_UDID` to choose a particular available iPhone. `scripts/build-apple.sh ios` only builds for a generic iOS Simulator; it does not boot or test a device. A generic Simulator build is separate from the unsigned physical iOS build above; signing, installation and runtime interaction are further stages. TestFlight, notarization and App Store distribution remain outside this local preview.

## Local-first v1

Start in **Today → Import your plan**, or **Settings → Choose Markdown / Paste a plan**. Preview the recognized tasks, confirm import, and choose any numbered week. Old dates never lock tasks or impose an overdue status.

- **Today:** five track meters, next task, weekly closing milestone, study target, focus timer and the Career opportunities entry point.
- **Plan:** week/track filters, local checkmarks and read-only imported completions.
- **Progress:** XP, streak, seven-day activity chart and your study journal.
- **Play:** manual League allowance and productive recovery.
- **Settings:** Paper/Night appearance, Markdown import/connection, targets/allowance, JSON export, reviewed restore and confirmed local recovery.

Focus supports 15/25/45/60-minute sessions with pause, resume and restart persistence. A finished timer counts only when explicitly logged, once. Manual study logs accept 1–480 minutes and an optional task/note. Checkmarks and logs are separate: each unique completed task earns 20 XP, and each valid study minute earns 1 XP. See [progress semantics](docs/domain.md).

League play starts with a 3-hour allowance. At the limit, the app marks play locked until 3 new productive hours earn another window. Settings offer 3/4/5 hours once per local Monday-based week; changes after play starts wait for the next earned window. Recovery clips work to after the lock and counts overlapping periods once. This is manual accountability, not game-client detection or OS blocking. See [the play rules](docs/play-balance.md).

[Preview the Play screen](docs/images/play.png). Manual logs are estimated work periods; focus recovery uses its saved timed segments, so delaying a completed session's Log action does not turn old work into new recovery.

The [synthetic sample](Apple/Examples/SyntheticPlan.md) is safe for demos and bug reports:

```markdown
### W1 — Start small
- [ ] #agentic Build a tiny tool-calling demo
- [ ] #security Explain a sample threat model
- [ ] #sysdesign Sketch an upload queue
- [ ] #go Test a toy module
- [ ] #career Draft a fictional project summary
```

Imported files are read only. On Mac, connect a Markdown file in Settings to retain read-only access across launches, then preview and explicitly apply source refreshes. File/paste snapshot import remains available on both platforms. Sources are never written; see [connection behavior](docs/source-connection.md).

State and the focus timer use atomic local JSON files, with no cloud account or external runtime dependency. Export a private JSON backup, then use **Restore a backup** to compare saved data before confirming replacement. Restore keeps an exact dated copy of existing data, preserves the current League obligation and weekly settings limit, and requires idle focus. Imported old logs earn no play recovery. See [restore behavior and limits](docs/backup-restore.md). Private GitHub import, Keychain credentials, local persistence migration, CloudKit sync, widgets, notifications, App Intents and Live Activities remain implementation work.

**Today → Career opportunities** opens a manual local pipeline: save roles, choose a stage, plan a next action and optional date, and link your project evidence. Edit, close/archive, reopen or explicitly delete records. The default pipeline is empty; no jobs are fetched and links open only when selected. Private exports and reviewed restore include these records. See [opportunity behavior, privacy and validation](docs/opportunities.md).

Mac and iPhone keep independent local data; there is no cross-device sync. The Mac bundle and `swift run` may use different Application Support locations because the bundle is sandboxed. Use the same launch method when checking restart persistence. Exports contain plan text and study notes; keep personal exports private.

## Develop

Both Xcode targets compile `Sources/LockInApp` through a synchronized folder and link the repository's `LockInCore` package product. New shared app Swift files participate automatically. SwiftUI stays in the app; the core stays Foundation-only.

```sh
scripts/build-apple.sh all
# Only needed after changing the project specification:
scripts/generate-apple-project.sh
```

Regeneration uses **XcodeGen 2.48.0** (`brew install xcodegen` if that version is available; otherwise install the [2.48.0 release](https://github.com/yonaskolb/XcodeGen/releases/tag/2.48.0)). Commit `Apple/project.yml` and the generated project together. Build logs stay under ignored `artifacts/apple/`; DerivedData stays ignored. The generator is a development tool, not an app dependency. See [contributing](CONTRIBUTING.md), [architecture and JSON ADR](docs/ARCHITECTURE.md), and [imported skill inventory](docs/SKILLS.md).

Licensed under [MIT](LICENSE). Imported skill licenses remain in their own directories.

## Development team memory

Use **Lock In — Team HQ** for priorities and feedback, with one [manager dashboard](https://github.com/Pablomm12/lock-in-app/issues/31), [manager guide](docs/team/MANAGER.md) and [shared state](docs/team/STATE.md). Authorized development continues while human acceptance waits; the dashboard records last-verified execution rather than guaranteed continuous liveness.

The user manages six documented roles: coordinator/product, design/SwiftUI, core/Swift, data/reliability, quality and delivery. [Role memories and shared state](docs/team/README.md) let new chats load durable project context. For example: “Read AGENTS.md, docs/team/STATE.md and docs/team/DESIGN.md, then take the design role.” Verify current source/issues and update the role/state at handoff; these files do not imply hidden chat-history retention.
