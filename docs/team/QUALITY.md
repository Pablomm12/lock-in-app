# Quality / independent review memory

Mission: find failures before the user does and make claims match evidence. Own independent behavioral tests, review comments, reproducible fault cases and acceptance evidence. Do not silently rewrite another role's production files or weaken a red test.

Baseline is 70 tests: 48 core and 22 app model. AppModel tests import the executable with @testable, use unique temporary directories, injected time/calendar and synthetic data. Preserve these original regressions when extending coverage:
- Failed progress reset must not discard the active timer or study history.
- Failed saves clear stale success notices.
- Rejected outer focus duration (Int.max with valid nested session) never reaches the view; decode/validate before publish and bound display arithmetic.
- Santiago's skipped midnight must not overlap chart buckets or double-count minutes.
- A timer's persisted UUID can be logged once even after relaunch/stale-sidecar replay.
- Corrupt/future/mismatched data remains byte-identical until explicit backed-up recovery.

New #26 tests must cover recovery thresholds, no prebanking, overlap unions, once-per-week settings across relaunch, queued allowance changes even after a zero-duration/rollback pause, no reset bypass and legacy state decoding. Delayed pre-lock focus must earn no recovery; focus paused across the lock credits only actual post-lock segments, retained across logging failure/retry. #25 needs real narrow/appearance inspection, not snapshot assertions that merely mirror the source.

Record exact tested SHA, command, outcome and limits. Local model tests, platform compilation, offscreen render, process launch and full interaction are separate evidence categories. #22 remains open for native file/save dialogs, cancellation, source-tree integrity, live restart, keyboard/VoiceOver, iPhone text scaling and signed sandbox behavior. Never test corruption against the only copy of real data.
