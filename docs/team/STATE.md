# Shared team state

Updated: 2026-11-30. Manager: the user. Repository: [Pablomm12/lock-in-app](https://github.com/Pablomm12/lock-in-app).

Main conversation: **Lock In — Team HQ**. [Manager guide](MANAGER.md) · [current status dashboard](https://github.com/Pablomm12/lock-in-app/issues/31). An ongoing development goal is active; do not claim stopped workers are running. The design worker's final move to main stopped on quota and was taken over by HQ; its completed visuals remain preserved and reviewed.

## Product
Native Mac/iPhone companion for sustainable career preparation. Five tracks: Agentic AI, Security, System Design, Go/Open Source, Career. Historical roadmap dates are context, never overdue gates. Imported Markdown is a read-only snapshot.

## Implemented baseline
Core parsing/progress and storage/focus PRs #5/#6, Apple delivery #16, native UI #17, independent lifecycle tests #19, CI isolation #24, team memories #28, play balance #29 and terminal design #30 are merged. The expanded suite has 90 tests (59 core + 31 app model), plus required Mac and generic iOS builds. Today/Plan/Progress/Play/Settings, import, logs, focus persistence, export, explicit backup/recovery and League allowance/recovery are implemented.

## Active work
- #25 / PR #30: merged after independent visual/source review and all required checks. Paper/Night covers every destination and sheet, including League states; the open allowance Settings row refreshes weekly eligibility without writing state.
- #26 / PR #29: implemented and merged. Settings changes retain the current cycle even after zero-duration/rollback pauses. Focus recovery uses actual saved work segments; manual periods are estimates. The final source passed 90 repository tests and 19 independent private probes, with no remaining review blockers.
- #20 / PR #21: merged at `829d76b` after independent review and all required checks. [v0.1.0-alpha.1](https://github.com/Pablomm12/lock-in-app/releases/tag/v0.1.0-alpha.1) is a source preview with refreshed guides, Paper/Night/Play screenshots and Team HQ routing.
- #7 / PR #32: implemented and awaiting independent review. Reported branch evidence is 120 repository tests and both unsigned Apple builds; this is not yet the merged main baseline. Persistent Mac read-only bookmarks remain separate from AppState/export, with previewed reconciliation and external-source failure isolation.
- #9: a separate worker owns the validated restore engine and tests; HQ owns AppModel/Settings integration after #7 lands. Preserve current local League obligations, exact original rollback bytes and idle-focus safety.
- #10: [migration/sync architecture](../sync-migration.md) is proposed; executable local migration #33 and opt-in remote synchronization #34 have separate gates. The architecture document does not close #10's write-and-test requirement.
- #22: live Mac/iPhone acceptance remains open. Fresh Mac build/background launch succeeded, but native inspection currently fails Accessibility permission checks despite discovery reporting granted. Earlier locked-screen and CoreSimulator mismatch observations are historical; recheck each host condition. Offscreen renders are layout evidence only.

## Decisions to preserve
Swift 6, macOS 14+, iOS 17+, no external runtime dependencies. Versioned atomic local JSON for the preview; SwiftData/CloudKit is a later migration. Play balance is optional additive state, so older files remain readable. No prebanking productive work, no double-counted recovery intervals, no generic progress reset bypass for game recovery.

## Next integration sequence
Review and integrate source refresh #7 / PR #32, then finish the restore engine's user-visible flow in #9 and independently review it. Advance local migration #33 after the architecture and reliability gates; remote sync #34 stays off until its account/provisioning/device gates pass. Keep #22 open until real interaction checks pass; its pending acceptance does not block independent implementation. Follow-up issues #8/#11–#15 cover secure GitHub import, widgets, reminders, intents, Live Activity and opportunities. Use the manager dashboard for executor liveness and quota stops; this file records durable project state.
