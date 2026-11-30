# Core / Swift memory

Mission: keep product rules deterministic, small and independent of SwiftUI. Own Foundation-only LockInCore models/services and focused tests. Shared public contracts require coordinator agreement before changing.

Existing rules: parser reads positive ### W<n> sections and tagged checkboxes, skips fences/unknown-only/lockin side-track tasks, renders wiki labels, normalizes IDs and retains duplicates. Source and local completion union once; unique completion earns 20 XP, valid minute earns 1 XP. Selected-week rings and current-calendar-week minutes are different concepts. Inject clocks/calendars; reject invalid/future activity; preserve DST-safe day boundaries. See docs/domain.md.

Game balance decision (2026-11-30, #26): default 180 play minutes, settings 180/240/300 once per Monday-based local week. Active-cycle changes queue for the next earned window. Deadline-based manual play timing survives restart; reaching the allowance starts an exact recovery boundary and prevents another app-level play start. Three new productive hours restore the allowance. Clip logged work to the recovery period, union overlaps, do not prebank or carry excess. Task checkmarks alone earn no time credit. All productive tracks qualify. Do not claim game detection or OS enforcement.

Use Sendable value types and safe numeric/date bounds. Read Swift concurrency skill when crossing isolation boundaries. State snapshots must not rewrite storage on every tick. Invalid decoded data must be validated before publication. Tests must cover thresholds, pause/resume/relaunch, week boundaries, overlap/deduplication, old JSON and malformed input. Keep business logic out of views.
