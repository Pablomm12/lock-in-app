# Shared team state

Updated: 2026-11-30. Manager: the user. Repository: [Pablomm12/lock-in-app](https://github.com/Pablomm12/lock-in-app).

Main conversation: **Lock In — Team HQ**. [Manager guide](MANAGER.md) · [current status dashboard](https://github.com/Pablomm12/lock-in-app/issues/31). An ongoing development goal is active; do not claim stopped workers are running. The design worker's final move to main stopped on quota and was taken over by HQ; its completed visuals remain preserved and reviewed.

## Product
Native Mac/iPhone companion for sustainable career preparation. Five tracks: Agentic AI, Security, System Design, Go/Open Source, Career. Historical roadmap dates are context, never overdue gates. Imported Markdown is a read-only snapshot.

## Implemented baseline
Core parsing/progress and storage/focus PRs #5/#6, Apple delivery #16, native UI #17, independent lifecycle tests #19, CI isolation #24, team memories #28 and play balance #29 are merged. The expanded suite has 90 tests (59 core + 31 app model), plus required Mac and generic iOS builds. Today/Plan/Progress/Play/Settings, import, logs, focus persistence, export, explicit backup/recovery and League allowance/recovery are implemented.

## Active work
- #25: user-directed pixel terminal redesign; Paper/Night palettes, monospaced hierarchy, pixel graphics and meters. Design agent owns visual app files; coordinator integrates.
- #26 / PR #29: implemented and merged. Settings changes retain the current cycle even after zero-duration/rollback pauses. Focus recovery uses actual saved work segments; manual periods are estimates. The final source passed 90 repository tests and 19 independent private probes, with no remaining review blockers.
- #20 / PR #21: first-use guide, synthetic app screenshot and final evidence. Hold until the current features and checks are integrated; refresh screenshot for the new design.
- #22: live Mac/iPhone acceptance remains open. Locked host screen and a CoreSimulator/Xcode version mismatch prevented interaction tests. Offscreen renders are layout evidence only.

## Decisions to preserve
Swift 6, macOS 14+, iOS 17+, no external runtime dependencies. Versioned atomic local JSON for the preview; SwiftData/CloudKit is a later migration. Play balance is optional additive state, so older files remain readable. No prebanking productive work, no double-counted recovery intervals, no generic progress reset bypass for game recovery.

## Next integration sequence
Review and verify #25/#26 independently, resolve overlap only in navigation/settings, merge parents before stacked children, refresh docs/render/evidence, then tag a clearly marked preview. Keep milestone #22 open until real interaction checks pass. Follow-up issues #7–#15 cover refresh, secure GitHub import, restore, sync design, widgets, reminders, intents, Live Activity and opportunities.
