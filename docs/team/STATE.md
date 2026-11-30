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
- #20 / PR #21: refreshed first-use guide, synthetic Paper/Night/Play screenshots, Team HQ guide and integrated evidence. Final independent documentation review is in progress; current-head CI passes all required checks.
- #7: a scoped data worker is implementing persistent read-only Mac source reconnect and previewed refresh. Development may proceed while #22 awaits runtime acceptance; source-specific sandbox checks remain required before claiming them passed.
- #22: live Mac/iPhone acceptance remains open. Locked host screen and a CoreSimulator/Xcode version mismatch prevented interaction tests. Offscreen renders are layout evidence only.

## Decisions to preserve
Swift 6, macOS 14+, iOS 17+, no external runtime dependencies. Versioned atomic local JSON for the preview; SwiftData/CloudKit is a later migration. Play balance is optional additive state, so older files remain readable. No prebanking productive work, no double-counted recovery intervals, no generic progress reset bypass for game recovery.

## Next integration sequence
Finish the reviewed handoff PR #21 and tag a clearly marked source preview. Local source refresh #7 is already assigned; validated restore #9 is next, before the rest of the milestone backlog. Keep #22 open until real interaction checks pass; its pending acceptance does not block independent implementation. Follow-up issues #8/#10–#15 cover secure GitHub import, sync design, widgets, reminders, intents, Live Activity and opportunities. Use the manager dashboard for executor liveness and quota stops; this file records durable project state.
