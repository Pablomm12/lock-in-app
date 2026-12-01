# Ordered delivery plan

This is a sequence of small tickets, not a calendar of overdue work. Historical plan dates never gate usage. Each ticket gets one branch and PR from current `origin/main`, a Conventional Commit title, focused checks, and independent review before squash merge. Use [Team HQ](team/MANAGER.md) and [dashboard #31](https://github.com/Pablomm12/lock-in-app/issues/31) for current ownership and last-verified execution.

## Current delivery state

Main **`677f9c95dd31048c97150b77ed5acb889f0f5a8d`** includes the reviewed career and phone handoffs: **191 repository tests (91 core + 100 app model)** and unsigned Mac, generic Simulator and physical iPhoneOS compilation evidence. The [alpha.2 source preview](https://github.com/Pablomm12/lock-in-app/releases/tag/v0.1.0-alpha.2) remains tagged at earlier `0eeeba4`; it predates career integration. Source reconnect [PR #32](https://github.com/Pablomm12/lock-in-app/pull/32) and full restore [PR #36](https://github.com/Pablomm12/lock-in-app/pull/36) are reviewed and merged.

Career [PR #37](https://github.com/Pablomm12/lock-in-app/pull/37) merged at `677f9c9` after the stale-editor overwrite fix, independent full-feature re-review at `1a37d1ec164741783b2d1a5b92f5e122b174b71f`, unchanged-product identity verification at rebased head `1b6302f1e7b1498ea0b5149b085a3b2da5782c49` and four green required checks. Seven independent career probes are separate from the 191 repository tests. Fresh unsigned physical iOS compilation includes the career source at that rebased head.

Phone readiness [PR #38](https://github.com/Pablomm12/lock-in-app/pull/38), reviewed head `89ec7c93d6e38797e30476d2294382cc57479ca7`, merged at `a6fa77b086c0428732ba7fc0e1badf1bf3d01500`. The [phone handoff](PHONE-TESTING.md) retains its earlier proof baseline and separates compilation, signing, installation and interaction; [TRY-IT.md](TRY-IT.md) covers current career entry points. [#22](https://github.com/Pablomm12/lock-in-app/issues/22) remains open for actual runtime acceptance and does not freeze implementation.

## P0 — Reliable local loop

Implemented: native Today/Plan/Progress/Play/Settings; read-only file/paste import; five tracks; selected weeks and stable local checkmarks; manual study logs and persisted focus; League allowance/recovery; export, reviewed restore and explicit recovery. Data uses atomic local JSON, with separate focus/source files and no cross-device sync. A source preview is not signed binary distribution or runtime acceptance.

The acceptance gate is a repeatable synthetic session on Mac and iPhone: import, choose a week, check off a task, log time, restart and restore the same local progress. Record Simulator separately from a physical phone; generic builds and offscreen renders cannot close the gate. Follow [TRY-IT.md](TRY-IT.md), [PHONE-TESTING.md](PHONE-TESTING.md) and [TESTING.md](TESTING.md). Test corruption only against disposable data with retained backups. Real-phone League lock/recovery uses normal UI and real elapsed time, with no clock/JSON bypass.

Preserve: source files are never written; old dates are context; 3h default League allowance, 3/4/5 settings once per local Monday week, changes after play starts queued for the next cycle; 3 new productive hours after lock earn a fresh window. No prebanking, overlap double-counting or reset/restore escape from an existing obligation.

## P1 — Durable sources and persistence

Career and phone readiness are integrated; continue the next scoped reliability/implementation work. Continue independent reliability and implementation work while host or human checks wait. The order below keeps executable local migration before remote sync; a design document does not deliver either implementation.

| Order | Ticket | Delivered boundary / remaining acceptance |
| --- | --- | --- |
| 1 | [Mac read-only source #7](https://github.com/Pablomm12/lock-in-app/issues/7) / PR #32 | Delivered selected-file bookmark reconnect and reviewed refresh/reconciliation; source integrity and failure isolation tested. Signed sandbox picker/relaunch/revoked-grant acceptance remains #22. iPhone remains file/paste snapshots. |
| 2 | [Validated restore #9](https://github.com/Pablomm12/lock-in-app/issues/9) / PR #36 | Delivered comparison, explicit replacement, exact original-byte backup, validated reload and idle-focus guards. Preserve local League obligations, source/focus sidecars and stale-review checks; native dialog/device acceptance remains #22. |
| 3 | [Migration design #10](https://github.com/Pablomm12/lock-in-app/issues/10) / [proposal PR #35](https://github.com/Pablomm12/lock-in-app/pull/35) | Architecture merged as a proposal: mapping, identity/privacy, backup/rollback and account gates. No executable SwiftData migration or CloudKit transport is delivered; #10's implementation requirement remains open. |
| 4 | [Verified local migration #33](https://github.com/Pablomm12/lock-in-app/issues/33) | Implement the local adapter and idempotent interruption/retry path; retain original JSON and export; verify parity, focus/League obligations and rollback before activation. No remote transport required. |
| 5 | [Opt-in remote sync #34](https://github.com/Pablomm12/lock-in-app/issues/34) | After #33 parity/recovery: account-isolated events, offline/conflict/deletion and sign-out evidence, explicit provisioning and multi-device/account tests. Stay off until gates pass; shared play needs its own controller/handoff acceptance. |
| 6 | [Private GitHub read-only import #8](https://github.com/Pablomm12/lock-in-app/issues/8) | Separate adapter work: explicit repository/path, least-privilege credential in Keychain, safe offline/rate-limit/revocation/cancellation behavior; no secrets in JSON/exports/logs. Not implemented or needed for local testing. |
| 7 | [Functional widgets #11](https://github.com/Pablomm12/lock-in-app/issues/11) | Implement an app-owned shared snapshot, useful next task/progress, timeline/stale state and correct deep links; no vault/token access from extensions. Require real supported-device evidence. |

See [the migration proposal](sync-migration.md) for implementation gates. Do not claim sync from the ADR, add empty extension targets, or require cloud/account setup to use the local app.

## P2 — Optional native integrations and career

| Order | Ticket | Implementation / acceptance still needed |
| --- | --- | --- |
| 1 | [Local notifications #12](https://github.com/Pablomm12/lock-in-app/issues/12) | Contextual permission, user-selected reminders, timezone/DST/rescheduling checks, clean disable and usable denied state. |
| 2 | [App Intents #13](https://github.com/Pablomm12/lock-in-app/issues/13) | Use the same validated log action with explicit track/duration, duplicate/error handling, privacy-aware responses and device shortcut evidence. |
| 3 | [Focus Live Activity #14](https://github.com/Pablomm12/lock-in-app/issues/14) | Use real persisted focus state; start/update/end/cancel, expiry/relaunch and availability fallback; real-device evidence before claiming Dynamic Island support. |
| 4 | [Career opportunities #15](https://github.com/Pablomm12/lock-in-app/issues/15) / PR #37 | Delivered by PR #37: local capture/stages/next actions/project evidence and stale edit/delete protection, with independent review and CI. Remote fetching, scraping, applications and messaging remain absent. Actual career phone interaction remains #22; use the synthetic daily test. |

Each integration remains functional, opt-in where appropriate and independently testable. Native extensions, migration and sync remain implementation work; the local career pipeline is delivered.
