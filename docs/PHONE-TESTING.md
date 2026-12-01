# Test Lock In on an iPhone

Phone testing can start from the current source after local Xcode signing and device
setup. Open **`Apple/LockIn.xcodeproj`**, select the **`LockIn-iOS` scheme and target**,
and run on your iPhone. The app targets **iOS 17.0+**; the actual phone OS must also be
supported by the installed Xcode. No XcodeGen, TestFlight or purchase is needed for
personal device testing. A free Personal Team works, with provisioning that expires
after seven days and requires rebuilding/reinstalling. See Apple's
[personal device account requirements](https://developer.apple.com/help/account/basics/about-your-developer-account).

## Evidence and limits

Readiness checked on 2026-11-30 against main **`0eeeba49a10b5cfa443a32b70ac4cdc9f481e76a`**
(source/backup restore baseline). This handoff changes only documentation and the build
script. Career/opportunities [PR #37](https://github.com/Pablomm12/lock-in-app/pull/37)
is separate; repeat builds and its smoke check after integration.

| Stage | Evidence on this host |
| --- | --- |
| Source ready for acceptance | `swift test` passed all 169 repository tests (83 core + 86 app model); `scripts/build-apple.sh all` passed Mac and generic Simulator builds. See [testing coverage](TESTING.md). Required CI and independent review remain PR gates. |
| Unsigned physical iOS compiled | `scripts/build-apple.sh ios-device` succeeded with Xcode 27.2 (27B52), iPhoneOS 27.2 SDK, Swift 6 language mode. arm64 Mach-O identifies platform IOS, minimum iOS 17.0. |
| Device discoverable | One available physical iPhone reported by bounded `xcdevice` discovery. This is not an install or a check of Developer Mode. |
| Development signing | Not verified: no valid code-signing identities in the current keychain search and no local provisioning profiles found; committed project team is intentionally empty. Existing Xcode accounts/teams must be checked in Xcode. |
| Signed / installed / interactively tested | None performed in this handoff. The compiled bundle is unsigned and cannot be used as an installable phone build. |

CoreSimulator is still 1174.9.2 while Xcode expects 1174.21.0; Simulator support is
disabled in build diagnostics. That did **not** prevent the physical iOS compilation.
CoreDevice also differs from the selected Xcode's expected version; its `devicectl`
wrapper attempted first-launch component setup during help, failed authorization,
and a later help probe timed out. Fallback `xcdevice list --timeout=10` completed.
Physical deployment remains unverified. If Xcode requests first-launch/device support
when selecting the phone, let the owner complete that requested setup; do not make a
Simulator repair a prerequisite solely because of the Simulator warning. No successful
component setup, signing or app installation was performed. Account and device setup
remain owner-operated steps.

Raw discovery/signing/build output stays in ignored local reports and build artifacts.
Public reports must omit device names/UDIDs/serials, account emails, team/certificate
identifiers, personal paths and real study history.

## Reproduce compilation without a phone or signing

From the repository root on a Mac with the selected full Xcode:

```sh
scripts/build-apple.sh --help
scripts/build-apple.sh ios-device
```

The explicit command is:

```sh
xcodebuild -project Apple/LockIn.xcodeproj -scheme LockIn-iOS \
  -configuration Debug -sdk iphoneos -destination 'generic/platform=iOS' \
  -destination-timeout 30 -derivedDataPath DerivedData/apple-ios-device \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY='' build
```

The result is `DerivedData/apple-ios-device/Build/Products/Debug-iphoneos/LockIn.app`;
the ignored log is `artifacts/apple/ios-device-build.log`. `CONFIGURATION=Release`
selects Release. The destination timeout bounds device selection, not the whole build;
automation should also impose a process timeout (this check used a 600-second bound
with termination of only its own process group if it expired; the build finished in time).

Existing meanings stay intact: `ios` builds generic **Simulator**, `macos` builds Mac,
and `all` runs **macos + ios**, without adding a device build or signing to CI.

## Minimum human steps to run

1. Connect the iPhone with a data cable and unlock it. Approve **Trust This Computer**
   if asked. In Xcode's run-destination menu choose **Manage Devices…** / **Device Hub**
   (older Xcode: **Window → Devices and Simulators**) and select the phone. Wait for
   pairing/preparation or address the specific device-support message shown there.
   See Apple's [device pairing guide](https://developer.apple.com/documentation/xcode/managing-your-simulated-and-physical-devices-in-device-hub).
2. Open the project and select **LockIn-iOS**. In that target's **Signing & Capabilities**,
   use the intended existing **Team** and **Automatically manage signing**. If no account
   is available, the owner signs in through **Xcode → Settings → Apple Accounts**
   (older versions: **Accounts**) and chooses the Personal Team. Use **Set Up Signing**
   if displayed; choose a unique bundle identifier if Xcode reports a conflict.
   Xcode may register the phone and create development signing assets during this
   owner-operated step. Keep these personal changes in a disposable local copy of the
   checkout and never commit them. See Apple's [signing and Run instructions](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices).
3. If requested, on the phone enable **Settings → Privacy & Security → Developer Mode**,
   restart, then unlock and confirm **Enable** with the passcode. The switch may only
   appear after pairing begins. See Apple's [Developer Mode instructions](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device).
4. Select the **actual iPhone** as run destination and choose **Product → Run** (⌘R).
   Use Xcode's normal signed build, without the unsigned command above or its signing
   overrides. Complete any device prompts, verify **Lock In** opens, then run the smoke
   checks below. Record each stage separately; successful signing alone is not launch
   or interaction evidence.

An iPhone was already discoverable during preparation, so pairing may already be done.
Skip completed setup. If Xcode blocks deployment, record its exact sanitized error;
do not reset the phone, replace certificates, switch accounts or install unrelated
components as a troubleshooting shortcut.

## Synthetic first-run smoke test

Use a fresh disposable test installation/bundle identifier and synthetic data only.
Keep any existing Lock In data; do not uninstall or overwrite a populated installation
to make a test pass. Copy [SyntheticPlan.md](../Apple/Examples/SyntheticPlan.md) to a
disposable Files folder accessible to the phone (AirDrop or Files is sufficient).
Keep exports in a different test folder. For paste import, paste that same fixture.
The first pass takes about 20 minutes including the shortest supported focus session;
full League timing is a separate longer check.

| Check | Action and expected result |
| --- | --- |
| Launch, navigation, import | Open Today/Plan/Progress/Play/Settings. Choose Markdown, cancel once, then review and apply the fixture; repeat with Paste a plan. Only the confirmed snapshot replaces the plan; all five tracks and two weeks are usable. Old heading dates are not overdue gates. |
| Source stays read-only | Retain a before/after copy of the selected fixture: compare SHA-256, modification time and folder file names after import, checkoff, logging and relaunch. No Markdown edits or source-folder sidecars should appear. For a cloud Files provider, compare the same provider copy after it has settled; retain measurements privately. |
| Tasks and history | Select W2, check and uncheck one task, log 1 minute with a fictional note, inspect Progress, terminate/reopen. Week, local completion and one history entry persist; source checkmarks remain part of the snapshot. |
| Focus | Choose 15m, start, pause/resume, background briefly and reopen. Remaining time follows elapsed active time. Let the session finish, explicitly log once, confirm one entry, then choose **New session**. Do not change the device clock or modify stored JSON to accelerate it. |
| League quick check | In Play, start the default 3h timer, background/reopen, then pause. Elapsed time survives relaunch and pause stops it. In Settings try an allowance choice; after play has begun it queues for the next cycle, and only one change is allowed per local Monday week. The app does not block the game client. |
| Backup/restore | With focus idle, export synthetic JSON outside the source folder, change a local task/log, choose **Restore a backup…**, review and cancel; changes remain. Review again and explicitly confirm; study state returns to the export while the current League obligation/settings remain. Imported logs earn no recovery. Relaunch and verify. While a focus session is begun/paused, restore must remain unavailable; discard only that synthetic session when done. |
| Appearance/accessibility | Switch Paper → Night → Paper; relaunch. Check portrait/landscape, large Dynamic Type, safe areas, keyboard dismissal, scrolling and VoiceOver labels across destinations, pickers, import/restore sheets and errors. Actions remain reachable and critical text legible. |
| Opportunities, after merge | On a commit containing PR #37, add a fictional opportunity and project evidence, change stage/next action, relaunch and verify persistence, then export/restore the synthetic data. Record that commit separately. This feature is absent from the baseline above. |

For full **League lock/recovery** acceptance, use normal UI and real elapsed time:
let the current allowance elapse (3h by default), verify locked state across relaunch,
then record 3h of new productive work after that boundary through focus/manual logs
that honestly represent those work periods. Verify the next allowance and any queued
setting. Checkoffs, pre-lock work and imported historical logs must not unlock it.
Do not edit clocks, ledgers or exports, import crafted recovery data, or add a test
bypass. Mark these long checks **pending** until actually completed; the quick smoke
pass does not establish them.

No corrupt-state injection is needed for this first run. Broader failure/recovery,
signed Mac sandbox and Simulator acceptance remain in [TESTING.md](TESTING.md).

## Local data and acceptance record

Storage is versioned atomic local JSON; focus and source settings use separate local
files. Mac and iPhone have independent state, with **no cross-device sync**, CloudKit,
automatic vault refresh or private GitHub import. Import reads a snapshot, never
writes to the imported vault. Mac additionally supports a saved read-only Markdown
connection and reviewed refresh; iPhone uses **file/paste snapshots**, without that
Mac bookmark connection. Manual JSON export/restore replaces study data and preserves
existing local League obligations; it is not continuous sync or a multi-file transaction.

Record tested commit, Xcode version, iPhone model/iOS version (no personal device name
or identifiers), signed/install/launch status, each smoke result and remaining checks.
Share only synthetic screenshots and sanitized errors. Relate results to
[#22](https://github.com/Pablomm12/lock-in-app/issues/22); keep it open until actual
runtime acceptance is recorded, including outstanding Mac and accessibility checks.
