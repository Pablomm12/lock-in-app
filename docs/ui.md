# Native app workflows

The app uses the Paper/Night pixel terminal system: monospaced hierarchy, original pixel graphics, sharp panels, dotted rules and segmented readouts. Mac navigation uses a resizable native split view; iPhone uses native tabs, with an adaptable sidebar on supported iPad systems. Cards reflow with offered width, task actions have explicit accessibility labels, and progress includes exact text without relying on color. See [design.md](design.md).

`AppModel` is `@Observable` and `@MainActor`. It owns UI state and serializes local persistence. Its clock, calendar and storage URL are injectable. Domain parsing, timing and summary calculations use the shared core implementations. No deadlines, historical dates, source paths or personal learning history are built into the UI.

## Daily use

- **Today:** select a plan week, see five completion readouts, choose the next incomplete task, check it off, set its focus task, or log study. The weekly boss is explicitly the selected week's final source task, since the current source contract has no separate milestone field. Weekly minutes use the current calendar week; plan-week selection changes task lists and meters.
- **Plan:** filter by track and toggle local completion. Tasks already completed in the imported source show a read-only checkmark and a source label. Focus buttons set a timer task. Changing an active timer requires finishing or discarding that session.
- **Progress:** real XP, streak, weekly minutes, all-plan completion counts, a seven-day study chart, all-plan track statistics and the complete local session journal. A quiet empty state appears until the first log. Finishing a timer alone grants no XP; checking off a task and logging study remain separate actions.
- **Play:** manually start/pause a League allowance; once used, record three new productive hours to earn another window. Settings offer 3/4/5 hours once per local Monday week and queue active-cycle changes. Actual focus work segments prevent delayed/pre-lock/paused time from becoming recovery; manual logs are estimated periods. This does not block the game client. See [play-balance.md](play-balance.md).
- **Settings:** choose a UTF-8 Markdown file or paste text, review recognized tasks and explicitly apply. Snapshot import keeps history and matching local task IDs. Mac also supports an explicit read-only connection and reviewed refresh; its bookmark is separate device-local configuration, never in exports. Source reads are bounded to 2 MB and scope ends after reading. Export includes plan/checkmarks/target/study notes and explains those private contents. JSON restore compares current/replacement data and requires confirmation, idle focus, unchanged current bytes and a verified original backup. Restore preserves current League obligations and focus/source sidecars; imported logs earn no recovery. Reset requires confirmation and keeps the plan, source checkmarks, target and League balance.

## Focus and storage

Today also opens the [career pipeline](opportunities.md) in a native sheet with detail navigation and a separate editor. Five primary destinations remain unchanged. Stage counts filter the board; search covers company/role/action/notes. Next actions retain earlier plans without overdue language. Closed records stay searchable; deletion requires confirmation. Optional user-selected dates and HTTP(S) evidence links never trigger automatic visits, rewards or messages.

Focus supports 15, 25, 45 and 60 minutes with start, pause, resume and confirmed discard. Core timing uses an end date and does not accumulate per-second drift. The display updates in a small `TimelineView` subtree. Duration, track and optional task lock when the session starts. A completed session offers one explicit log action; afterward it offers a new session. Each timer UUID is also its persisted check-in UUID, preventing repeat logging after repeated taps or relaunch. A paused, idle or running timer survives relaunch in an atomic app-owned JSON sidecar. Focus duration and decoded session duration must match.

State mutations become visible only after an atomic save succeeds. A failed save shows an actionable error and pauses further writes until a successful reload. Missing state starts with the synthetic core sample. Unreadable, corrupt or unsupported state and unreadable timer files are preserved and block changes. Settings offers retry and an explicitly confirmed recovery that copies existing local data files to unique `.backup` siblings before starting fresh. If recovery fails, backup copies remain and restoration is attempted. The app never uses imported Markdown as an output destination.

Progress reset validates both records before writing, keeps the old timer until state saves, and restores the previous state if the timer save fails. If rollback itself cannot finish, it attempts to preserve the prior state in a `.reset.backup` sibling and reports the recovery requirement. Each file write is atomic; resetting the state and timer together is not a crash-atomic multi-file transaction. Abrupt process termination between those writes remains a limitation of this initial JSON implementation.

Storage is versioned local JSON. [Validated restore](backup-restore.md) replaces only the study file and verifies reload before publishing success; uncertain replacement blocks writes until loading succeeds. [Connected source refresh](source-connection.md) remains explicit and read-only. CloudKit/SwiftData migration, widgets, notifications and Live Activities are separate milestones.

## Acceptance pass

Use only synthetic data and a disposable storage URL for automated model checks.

1. Launch, resize the Mac window, and inspect all five destinations in Paper and Night. Check compact iPhone layout, tab navigation, a large text size, VoiceOver labels and keyboard traversal.
2. Change weeks and track filters. Toggle a local task, relaunch, and verify it stays completed. Imported source completion should remain read-only.
3. Add a manual log with track, task, minutes and note. Verify XP, current calendar-week minutes, chart, journal and track totals update after save and survive relaunch. Canceling the sheet must add nothing.
4. Start focus, pause, resume and relaunch. Verify the deadline and selection survive. Advance an injected clock to finish, log twice and relaunch; exactly one check-in with that timer UUID must exist. Reset an unfinished timer only after confirmation.
5. Import a synthetic UTF-8 file and paste a synthetic plan. Preview before confirmation, cancel once, then import. Verify the source bytes are unchanged. Empty/unsupported input should explain how to add recognized tasks.
6. Export to a private disposable destination and inspect the JSON. It should contain only app state, without source URLs. Canceling export must be quiet. Confirm reset only after exporting and check the retained plan and target.
7. Put invalid JSON at the disposable state or timer URL. Relaunch; changes must be blocked and original bytes preserved. Retry must fail visibly until repaired. Confirm recovery and verify original bytes exist in `.backup` files before fresh state is written.

Build and verification evidence is recorded in the feature PR. Apple-target build status must be checked independently of the Foundation-only core suite.

## Sprint validation boundary

The source/restore baseline has 169 tests. Career adds 22 meaningful regressions for 191 total (91 core + 100 app model), with all original tests unchanged. These include exact-record edit and deletion confirmation guards for multi-window changes at the same clock time. Both native Apple targets compile unsigned. Synthetic offscreen `NSHostingView` opportunity captures cover empty/list/editor/detail and inline conflict states at 360/880 points in Paper/Night; these are layout evidence, not interactive acceptance. Earlier renders cover the five destinations, sheets, Play and restore comparison. A mounted Settings probe verifies weekly eligibility refresh without writes. A Swift compiler crash in the CI toolchain was avoided with explicit closures for main-actor binding setters.

Actual window interactions, native open/save dialogs, VoiceOver behavior and iPhone text scaling still require the acceptance pass above. Native automation was blocked by a locked/asleep display; the local CoreSimulator service version also differs from Xcode's. Neither limitation prevents the generic Apple builds, and neither has been treated as a successful runtime check.
