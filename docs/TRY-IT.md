# First daily test

Use the Mac build first. Run `swift test`, then `swift run LockIn` from the repository root. Alternatively open `Apple/LockIn.xcodeproj` and run **LockIn-macOS**. Keep using the same launch method when testing persistence.

1. The first screen explicitly labels its fictional starter plan. Choose **Import your plan**, then select a UTF-8 Markdown file or paste a copy. Preview recognized tasks and confirm. The app reads a snapshot; your source is unchanged.
2. Choose whichever numbered week you want to work on now. Old dates have no scheduling effect. Track aliases include `#oss`, `#git`, `#portfolio` and `#freelance`; `#lockin` side-track tasks are skipped. See [the import format](domain.md).
3. Pick one small task. Use **Set focus**, choose a duration and start. Pause/resume works; quitting and reopening retains the timer. After it finishes, explicitly log it once. Use **Log study** to record shorter work immediately.
4. Mark a task done separately when it is complete. Imported source checkmarks are read only. Open **Progress** to review minutes, XP, streak and history.
5. In **Play**, start the League timer whenever you play and pause when you stop. It survives closing the app. After the allowance is used, 3 new productive hours earn another window. Settings allow 3/4/5 hours once per local Monday week; an active-window change queues for the next earned window. The app marks play locked but does not block the game client. Automated tests exercise the long timing boundaries without a test backdoor in the app.
6. In **Settings → Your display**, try Paper and Night. The local appearance preference survives relaunch without changing study data.
7. Quit and reopen. Verify the imported plan, selected week, target, checkmarks, history, focus session and play balance. On Mac, **Settings → Local source** can connect a read-only file for reviewed refresh after relaunch. Export JSON from Settings to a private location.
8. Use the [acceptance checklist](TESTING.md) for failure/recovery and platform checks. Test corruption only with disposable data and a retained backup.

For iPhone, use **LockIn-iOS** in Xcode or `scripts/run-iphone-simulator.sh`. Generic iOS compilation has been verified separately from Simulator launch. On the development host, Simulator startup is blocked by an Xcode/CoreSimulator component mismatch; complete Xcode first-launch/component setup before runtime testing. Physical devices require local signing configuration.

Report bugs through the repository's bug template. Include the commit, platform/launch method, exact steps and sanitized evidence. Keep private plans, notes, exports, credentials and local paths out of public reports.

**Settings → Restore a backup** opens a comparison before replacement. Cancel once to verify no change, then restore a disposable export. Focus must be idle; finish logging and choose New session, or discard the session first. Existing study data is copied to a dated app-owned backup before replacement. Current League obligations/settings and the separate source connection are kept; imported study logs earn no new play recovery. A changed local file requires a refreshed preview. Corrupt/unsupported current data needs the separate backed-up recovery flow first.

This preview has no cross-device sync or automatic vault refresh. Each file write is atomic, but state and timer are separate files; a process crash during a two-file operation is not a database transaction. Restore replaces only study state, retains rollback bytes and verifies reload; it does not rewrite focus/source sidecars. Failed reported resets validate both originals and attempt rollback. Preserve backups when storage needs recovery.
