# Core / Swift memory

Mission: keep product rules deterministic, small and independent of SwiftUI. Own Foundation-only LockInCore models/services and focused tests. Shared public contracts require coordinator agreement before changing.

## 2026-11-30 — issue #15 career pipeline

Review: [PR #37](https://github.com/Pablomm12/lock-in-app/pull/37); documentation-only follow-up `5d5b209` leaves tested source unchanged.

Implementation source `ecb756a7e58d53f4bf45fd5efa74bd43e6cf90a0`, branch `Pablomm12/feat-career-opportunities`, adds Foundation-only `CareerOpportunity`, stable evidence UUIDs, record version 1, bounded validation, safe explicit HTTP(S) links, deterministic search/stage filtering and injected-clock/calendar next actions. Earlier dates remain usable; closed records remain stored; CRUD never changes XP or play recovery. The coordinator approved optional additive `AppState.opportunities` with legacy nil/empty preservation. All original 169 tests remain unchanged; 185 total pass (91 core + 94 app). Both unsigned Apple builds pass. Next: independent review and required CI before squash merge; see [opportunities](../opportunities.md).

Existing rules: parser reads positive ### W<n> sections and tagged checkboxes, skips fences/unknown-only/lockin side-track tasks, renders wiki labels, normalizes IDs and retains duplicates. Source and local completion union once; unique completion earns 20 XP, valid minute earns 1 XP. Selected-week rings and current-calendar-week minutes are different concepts. Inject clocks/calendars; reject invalid/future activity; preserve DST-safe day boundaries. See docs/domain.md.

Game balance decision (2026-11-30, #26): default 180 play minutes, settings 180/240/300 once per Monday-based local week. A persisted cycle-start marker keeps zero-duration/rollback pauses from changing the active-cycle rule. Active-cycle changes queue for the next earned window. Deadline-based manual play timing survives restart; reaching the allowance starts an exact recovery boundary and prevents another app-level play start. Three new productive hours restore the allowance. Manual logs supply estimated intervals; focus supplies actual timed work segments across pauses/retries and retains its completion timestamp. Delaying Log must not turn pre-lock work into recovery. Clip work to the recovery period, union overlaps, do not prebank or carry excess. Task checkmarks alone earn no time credit. All productive tracks qualify. Do not claim game detection or OS enforcement.

Use Sendable value types and safe numeric/date bounds. Read Swift concurrency skill when crossing isolation boundaries. State snapshots must not rewrite storage on every tick. Invalid decoded data must be validated before publication. Tests must cover thresholds, pause/resume/relaunch, week boundaries, overlap/deduplication, old JSON and malformed input. Keep business logic out of views.
