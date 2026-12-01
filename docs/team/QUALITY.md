# Quality / independent review memory

Mission: find failures before the user does and make claims match evidence. Own independent behavioral tests, review comments, reproducible fault cases and acceptance evidence. Do not silently rewrite another role's production files or weaken a red test.

## 2026-11-30 — fix for independently reproduced stale career edit

Independent review of `c3e7072` found that an editor could overwrite newer stage/evidence changes. [PR #37](https://github.com/Pablomm12/lock-in-app/pull/37) follow-up `d173f2ce5cbf493cef20bf06a2b7f284410bb9fe` requires exact opening/reviewed record equality for edits/deletion and preserves stale drafts with an inline return/reopen path. Six permanent tests cover archive/evidence loss, same-clock edits, stale deletion, deleted editors, unchanged edits/creation and preservation of other-window changes to different records. The original 169 tests remain unchanged; existing career tests only adopt the explicit safe API. Full `swift test`: 191 pass (91 core + 100 app); both unsigned platform scripts pass with the existing CoreSimulator mismatch/AppIntents metadata-skip limits. Four conflict renders were inspected at 360/880 points in Paper/Night. The reviewer's probe was not edited; the API change was communicated for reviewer-owned adaptation. Next: independent re-review and current-head CI; this implementation evidence is not review approval or #22 native interaction acceptance.

## 2026-11-30 — issue #15 implementation evidence awaiting independent review

Review: [PR #37](https://github.com/Pablomm12/lock-in-app/pull/37); documentation-only follow-up `5d5b209` leaves tested source unchanged.

Source `ecb756a7e58d53f4bf45fd5efa74bd43e6cf90a0`, branch `Pablomm12/feat-career-opportunities`: `swift test` passes 185 (91 core + 94 app), original 169 unchanged. New tests cover every stage/CRUD/relaunch, stable evidence identity, legacy nil/empty decode, unsafe links/bounds/date/version/duplicate rejection, missing/corrupt/future/directory save failures, success clearing, export/restore/reset/source refresh, exact play/focus preservation and injected-clock ordering. Both unsigned Apple build scripts exit 0; existing CoreSimulator mismatch and metadata-skip warning remain. Sixteen synthetic offscreen Paper/Night 360/880-point empty/list/editor/detail captures were inspected; native dialogs, live link opening, keyboard/VoiceOver speech, signed sandbox and iPhone runtime acceptance are unverified (#22). Next: independently review the final PR head and required CI, preserving this evidence distinction; no merge was performed.

The integrated source/restore candidate is 169 repository tests: 83 core and 86 app model; verify PR #36 merge/source before treating it as the live baseline. Independent review also ran 19 private probes; those are additional review evidence, not shipped suite tests. AppModel tests import the executable with @testable, use unique temporary directories, injected time/calendar and synthetic data. Preserve these original regressions when extending coverage:
- Failed progress reset must not discard the active timer or study history.
- Failed saves clear stale success notices.
- Rejected outer focus duration (Int.max with valid nested session) never reaches the view; decode/validate before publish and bound display arithmetic.
- Santiago's skipped midnight must not overlap chart buckets or double-count minutes.
- A timer's persisted UUID can be logged once even after relaunch/stale-sidecar replay.
- Corrupt/future/mismatched data remains byte-identical until explicit backed-up recovery.

Merged #26/PR #29 covers recovery thresholds, no prebanking, overlap unions, once-per-week settings across relaunch, queued allowance changes even after a zero-duration/rollback pause, no reset bypass and legacy state decoding. Preserve these checks: delayed pre-lock focus earns no recovery; focus paused across the lock credits only actual post-lock segments, retained across logging failure/retry. Merged #25/PR #30 has synthetic narrow/appearance render evidence; runtime acceptance remains in #22.

Record exact tested SHA, command, outcome and limits. Local model tests, platform compilation, offscreen render, process launch and full interaction are separate evidence categories. #22 remains open for native file/save dialogs, cancellation, source-tree integrity, live restart, keyboard/VoiceOver, iPhone text scaling and signed sandbox behavior. Never test corruption against the only copy of real data.
