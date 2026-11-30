# Testing Lock In

## Integrated preview evidence

The native app, independent lifecycle tests, League balance and Paper/Night design are merged through [PR #30](https://github.com/Pablomm12/lock-in-app/pull/30). The integrated source passes **90 repository tests: 59 core and 31 app model tests**. They use disposable storage, injected time/calendar and synthetic data, covering import/progress, timer persistence/idempotency, corrupt-state preservation, reset/recovery failures, DST chart boundaries, weekly play settings, overlapping recovery, actual focus work segments and clock corrections. Original failing regressions were retained. Independent gameplay review also passed 19 private probes; those are separate evidence and are not counted as shipped repository tests.

Both unsigned platform builds passed locally and in [integrated design CI](https://github.com/Pablomm12/lock-in-app/actions/runs/46469442871), whose log confirms all 90 tests. Synthetic Paper/Night renders were inspected across all destinations, sheets, Play states and narrow layouts; see [Today](images/today.png), [Night](images/today-night.png) and [Play](images/play.png). An isolated mounted Settings probe also verified the local-week allowance refresh without state-file writes. These macOS hosting checks do not establish iPhone runtime text scaling, native dialogs or VoiceOver speech.

Live native automation was blocked by a locked Mac screen. iPhone Simulator runtime startup was blocked by the Xcode/CoreSimulator mismatch described below. Dialog confirmation/cancellation, keyboard/VoiceOver behavior, signed sandbox access, and actual iPhone layout/interaction remain manual acceptance work in [#22](https://github.com/Pablomm12/lock-in-app/issues/22). The preview is available for that testing; those flows are not claimed as verified.

## Automated checks

From the repository root on a Mac with Xcode 16+ / Swift 6:

```sh
swift test
scripts/build-apple.sh all
```

The build script uses the committed Xcode project, separate DerivedData directories, and `CODE_SIGNING_ALLOWED=NO`. It builds the Mac application and generic iOS Simulator application, including their local `LockInCore` dependency. It needs neither XcodeGen nor a signing team. Logs are written to ignored `artifacts/apple/macos-build.log` and `ios-build.log`. CI runs package tests and each platform build on `macos-latest`, preserves build logs, and checks Conventional Commit PR titles. These build jobs do not exercise UI flows or prove physical-device support.

After editing `Apple/project.yml`, regenerate with XcodeGen 2.48.0 and confirm that a second run produces no diff:

```sh
scripts/generate-apple-project.sh
git diff -- Apple/LockIn.xcodeproj
```

The generated project uses synchronized app folders; normal shared Swift source additions do not require generation. Keep `project.yml` and the project in the same commit. See the [XcodeGen source specification](https://github.com/yonaskolb/XcodeGen/blob/2.48.0/Docs/ProjectSpec.md#sources) for synchronized folder behavior.

## Manual P0 acceptance

Use a disposable synthetic plan and disposable app state. Do not test corruption against the only copy of real progress. Record commit, Xcode version, OS/device, result, and sanitized evidence for each check. The preview implements the following flows; exercise them interactively before closing the release acceptance gate.

| Flow | Steps | Pass condition |
| --- | --- | --- |
| Mac launch | Run `swift run LockIn`; also run `LockIn-macOS` in Xcode | Window opens without a crash; document which launch context was used |
| iPhone launch | Run `scripts/run-iphone-simulator.sh`, or choose `LockIn-iOS` and an iPhone in Xcode | App installs and opens; record simulator model/runtime, separately from generic build results |
| File import, no writes | Copy `Apple/Examples/SyntheticPlan.md` into a disposable folder; hash all files and record names/mtime; import it, use the app, quit, and compare | Source tree has identical file contents/names/mtime; no sidecar, completion edits, or exports appear in it |
| Paste import | Paste the same plan; try empty text, no checkboxes, unknown tags, duplicate titles, and wiki links | Supported tasks appear with useful titles; clear empty/error state; no crash or embedded command execution |
| Old dates | Add an old date to the synthetic heading and import | Tasks remain usable with no overdue gate or negative judgment |
| Week selection | Switch between W1 and W2, then navigate away and back | Correct tasks/progress appear; selected week is retained as specified |
| Checkoff | Complete a task; undo it; repeat the action; inspect source-completed task | Local completion and progress are consistent, stable IDs prevent duplicates, source-completed work counts; source file is unchanged |
| Manual log | Log 15 minutes on a chosen track with a synthetic note; try zero/negative/non-numeric input | One valid history entry; minutes/progress update; invalid input has a visible explanation |
| Focus timer | Start a short session, pause, resume, reset; leave the screen/background briefly; finish and explicitly log once | Remaining time follows elapsed wall time; pause/reset work; no XP before logging; no accidental duplicate check-in |
| Restart | Import, choose W2, complete a task and log a session; fully quit/terminate and reopen using the same launch context | Plan, selected week, completion, goal and history return; timer restart persistence is not assumed unless explicitly implemented |
| JSON export | Export to a disposable destination outside the import folder; inspect it | Valid versioned JSON with synthetic plan/progress; no secrets; cancel/failure leaves state intact |
| Corrupt storage | Quit; back up the disposable state at `StateStore.defaultURL`; replace it with invalid JSON; relaunch and attempt changes | Visible load error; original invalid bytes remain until explicit recovery; app does not silently replace them with defaults |
| Future schema | Repeat with a valid JSON object carrying an unsupported schema version | Clear unsupported-version error; original file remains; no automatic destructive downgrade |
| Save failure | Use an unwritable disposable storage location through `StateStore(url:)` in a test/debug harness | Visible/reported save failure; last good state survives; no false success message |
| Responsive UI | Narrow/rescale Mac window; iPhone portrait/landscape; iPad split view when available; larger Dynamic Type, light/dark mode | Navigation/actions remain reachable, no clipped critical text, no required horizontal scroll; meaningful accessibility labels |
| Terminal appearance | Switch Paper → Night → Paper in Settings, open sheets, then relaunch | Display choice persists and all screens/native controls remain legible; study data is unchanged |
| League balance | Start/pause/relaunch; use a disposable clock-injected fixture for the allowance/recovery boundary; record new work in multiple tracks | At the limit play is marked locked; 3 new productive hours earn another window; overlapping/pre-lock work does not double-count or bank; generic progress reset retains the obligation |
| Weekly allowance | Choose 3/4/5 hours before play and after a cycle starts; attempt another choice in the same Monday week; cross the week boundary in a fixture | One change per local Monday week survives relaunch; active-cycle changes queue for the next earned window; open Settings refreshes availability |
| Focus recovery timing | Pause focus across a play lock; finish before the lock but log later; retry a failed focus log | Only actual post-lock timed segments qualify; paused/pre-lock time and delayed logging do not create recovery credit; each focus UUID logs once |

For a simple source-integrity check, run `shasum -a 256` and `stat -f '%N %m %z'` on every fixture file before and after. Keep the comparison local; published evidence must not reveal a real vault path or note. A signed sandbox test is separately required for the macOS entitlement boundary because unsigned builds do not prove it.

## Initial packaging evidence — 2026-11-30 (historical)

The initial packaging baseline was checked with Xcode 27.2 (27B52), Swift 6 language mode, macOS SDK 27.2, and iOS Simulator SDK 27.2. After rebasing onto both merged core features, all **48 Swift Testing tests passed**, and both generic platform builds succeeded without signing. Both app binaries contain arm64 and x86_64 architectures. The unsigned Mac bundle launched and remained running for a three-second process smoke check before termination. At that historical stage the app was a placeholder; that process check is not runtime evidence for the subsequent product UI.

Simulator launch was attempted through `xcrun simctl list devices available` from both the task shell and an Orca terminal. Discovery stalled in Xcode's first-launch setup. The build diagnostics report installed CoreSimulator **1174.9.2**, while Xcode requires **1174.21.0**, and disable simulator device support. No simulator installation, launch, or UI acceptance is claimed; complete the host's Xcode/CoreSimulator setup before retrying. Generic iOS Simulator compilation still succeeded.

Minimum deployment settings are macOS 14.0 and iOS 17.0; running on those oldest versions and on physical devices remains a separate validation matrix. No TestFlight, notarization, distribution signing, CloudKit, or extension validation has been performed. Two consecutive project generations produced identical project and scheme hashes.
