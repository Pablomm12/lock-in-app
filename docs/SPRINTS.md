# Ordered delivery plan

This is a sequence of small tickets, not a calendar of overdue work. P0 targets the next day's reliable local practice loop; historical dates in imported plans never gate usage. Each ticket gets one branch and PR from current `origin/main`, a Conventional Commit title, focused checks, and independent review before squash merge.

## P0 — Tomorrow's reliable local loop

The runtime acceptance gate is one repeatable session on Mac and iPhone Simulator: import a synthetic plan, choose a week, check off a task, log time, restart, and recover the same local progress. Until that gate passes, product flows remain under development even when packaging builds pass. A reviewed source preview may be tagged with this limitation stated explicitly; it is not a claim of completed runtime acceptance.

| Order | Small ticket | Acceptance criteria |
| --- | --- | --- |
| 1 | Apple delivery baseline ([#2](https://github.com/Pablomm12/lock-in-app/issues/2)) | Committed reproducible Xcode project; shared app folder; Swift 6, macOS 14 and iOS 17; Mac and generic Simulator builds without signing; package-test and Conventional PR title CI; launch evidence or explicit environment limit |
| 2 | Markdown plan parser and starter plan | Synthetic W1/W2 data; five tracks; source checkboxes and wiki-link text parsed; stable IDs including duplicates; unknown tags handled predictably; no old-date enforcement; focused parser tests |
| 3 | Versioned atomic local store | Round-trip a complete state; missing file distinguished from corruption; unsupported schemas fail visibly; failed save preserves last good file; corrupt file never silently replaced |
| 4 | Read-only import and plan navigation | File and paste import; clear import errors; week selection; useful empty states; source tree unchanged; Today/Plan/Progress/Settings reachable on both platforms |
| 5 | Checkoff and progress | Local completion survives restart; source completion counts; selected-week fractions stay in range; repeated actions do not duplicate rewards; injectable clock/calendar tests cover week boundaries |
| 6 | Manual log and focus timer | Validate positive duration; pause/resume/reset; end-date timing survives UI delays; log completed work explicitly, once; timer alone grants no XP; history and weekly minutes update correctly |
| 7 | Export, recovery, and responsive acceptance | Portable JSON export to a user-selected destination; visible load/save failures with original corruption retained; narrow Mac/iPhone/Dynamic Type checks; complete `TESTING.md` evidence and resolve release blockers |

P0 excludes widgets and sync. A launchable placeholder is a delivery milestone, not acceptance of the practice loop.

Tracking: [Apple delivery #2](https://github.com/Pablomm12/lock-in-app/issues/2), [core parser/progress #3](https://github.com/Pablomm12/lock-in-app/issues/3), [storage/timing #1](https://github.com/Pablomm12/lock-in-app/issues/1), [local UI #4](https://github.com/Pablomm12/lock-in-app/issues/4), and [independent lifecycle tests #18](https://github.com/Pablomm12/lock-in-app/issues/18). Implementation and automated/build evidence are available in the preview; live interactive acceptance remains the release gate. Start with [the daily test guide](TRY-IT.md), then record manual results in a focused issue.

## P1 — Durable sources and sync design

Prioritize the local loop's reliability. Independent source, restore and design work may proceed while host-dependent acceptance in #22 waits; each feature retains its own tests, review and runtime/sandbox acceptance gates. Pending human/device acceptance does not freeze the development queue. Keep source access read only.

| Order | Small ticket | Acceptance criteria |
| --- | --- | --- |
| 1 | [Mac vault bookmark access #7](https://github.com/Pablomm12/lock-in-app/issues/7) | Explicit folder picker; read-only security-scoped bookmark; balanced access; revoked/stale bookmark prompts for access again; no vault writes; signed sandbox test |
| 2 | [Bookmark refresh and plan reconciliation #7](https://github.com/Pablomm12/lock-in-app/issues/7) | Refresh a chosen plan; preserve logs and stable task completion; report removed/changed tasks; interrupted refresh preserves the last valid snapshot; no date gates |
| 3 | [Private GitHub read-only adapter #8](https://github.com/Pablomm12/lock-in-app/issues/8) | User-configured repository/path; least-privilege read-only credential in Keychain; no tokens in JSON, exports, logs, fixtures, or URLs; cancellation, rate limits, offline, revoked-token and malformed-content tests |
| 4 | [Validated backup restore #9](https://github.com/Pablomm12/lock-in-app/issues/9) | Preview and validate exported state before replacement; preserve the current and corrupt originals; unsupported schemas and cancelled restore never discard progress |
| 5 | [SwiftData + CloudKit design and migration ADR #10](https://github.com/Pablomm12/lock-in-app/issues/10) | Entity mapping, stable IDs, conflict/deletion policy, offline behavior, idempotent JSON migration, backup/rollback, and account-state matrix reviewed; implementation separately ticketed; no sync claim from design alone |
| 6 | Persistence adapter and migration implementation | Preserve JSON reader/export; migration survives interruption and retries; verify local parity before opt-in sync; original store retained until verified; create a focused implementation issue after #10 |
| 7 | CloudKit synchronization | Real-device two-account/device-state evidence, offline edits, conflict/deletion resolution, sign-out recovery, and visible failures; provisioning documented; create a focused implementation issue after #10 |
| 8 | [Functional widgets #11](https://github.com/Pablomm12/lock-in-app/issues/11) | Read an app-owned shared snapshot; useful next task/progress; timeline refresh and stale state; supported deep link opens the correct app view; no vault/token access from the extension; test on real supported devices |

## P2 — Optional system integrations

| Order | Small ticket | Acceptance criteria |
| --- | --- | --- |
| 1 | [Local notifications #12](https://github.com/Pablomm12/lock-in-app/issues/12) | Ask permission in context; useful user-selected reminder; timezone/DST and rescheduling checks; disable removes pending requests; denial leaves the local loop usable |
| 2 | [App Intents #13](https://github.com/Pablomm12/lock-in-app/issues/13) | Log an explicitly chosen duration/track through the same validated domain action; duplicate/error handling; privacy-aware responses; device shortcut evidence |
| 3 | [Focus Live Activity #14](https://github.com/Pablomm12/lock-in-app/issues/14) | Use the real focus-session state; start/update/end and cancellation; system expiry and app relaunch behavior; availability fallback; real-device evidence before claiming Dynamic Island support |
| 4 | [Career opportunities #15](https://github.com/Pablomm12/lock-in-app/issues/15) | User-controlled capture/import, source attribution, edit/archive, and useful next action; permission and privacy model for any remote source; synthetic fixtures; no unsolicited applications or messages |

No feature enters a release just to fill an extension target. Keep each integration functional, opt-in where appropriate, and independently testable.
