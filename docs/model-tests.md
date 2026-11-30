# AppModel lifecycle tests

`LockInAppTests` imports the executable module with `@testable import LockInApp`
and depends on `LockInCore`. The current SwiftPM toolchain supports testing this
executable dependency directly. Run the full suite with `swift test`, or only the
model suites with `swift test --filter AppModel`.

Every model is initialized on `@MainActor` with a unique disposable temporary
storage URL, a mutable injected clock, and an injected Gregorian calendar with
Monday week boundaries and a fixed UTC-5 timezone. Fixtures are synthetic. The
tests advance the clock directly, without sleeps, window launch, network access,
or writing to default Application Support storage. Temporary state, timer sidecars,
and backups are removed at teardown.

## Behavior covered

- Missing state and missing focus sidecars start normally without eager writes.
- Import retains history, goal, and matching local task completions; selects the
  first imported week; drops obsolete checkmarks; persists through relaunch;
  rejects empty plans without changing state or saved bytes.
- Local task toggles persist through relaunch. Source-completed tasks remain
  read-only and retain their completion without adding local checkmarks.
- Manual logs reject invalid durations, accept both range endpoints, bound note
  length, and persist injected timestamps, track, and task association. Summary,
  history ordering, streak, weekly minutes, and recent-day totals reflect the
  injected clock/calendar.
- Focus start, running relaunch, fractional pause, paused relaunch, resume, and
  completion preserve the selected duration/track/task and UUID. Started sessions
  lock selection. Early logging adds nothing. Completion alone grants no XP.
  Explicit logging adds exactly one check-in, including repeated taps, relaunch,
  and replay of a pre-log sidecar after the state already contains its UUID.
- Timer reset preserves study state and configuration while creating a new timer
  UUID. Progress reset preserves the plan, source-completed tasks, selected week,
  and weekly goal while clearing local completions, check-ins, and timer progress.
- Export decodes back into the current `AppState` without modifying storage.
- Corrupt state, corrupt focus, both corrupt, future state schema, mismatched
  record/session duration, and invalid nested focus Codable values block all
  mutation and export while preserving both original files byte for byte.
- Retry remains blocked while files are damaged, then loads repaired files without
  writing them. Explicit recovery creates fresh valid data only after preserving
  both exact original payloads in backup siblings and retaining older backups.
- Failed state/timer saves preserve current memory and original bytes, report an
  issue, block writes, and must clear stale success notices. Failed focus logging
  can be retried after repair with the same UUID and no duplicate check-in.
- Failed progress reset must preserve an active timer and its saved sidecar when
  state validation fails. A separate regression uses valid state/history and a
  corrupt focus sidecar, checking both memory and both files remain unchanged.

These are model behavior tests. They do not establish file-picker permission
behavior, sheet confirmation/cancellation, view layout, accessibility, or iOS
target compatibility; those require separate UI and Apple-target verification.

## Findings on UI commit `fa37d4c`

The first independent run found two production defects, left as failing assertions
for the UI owner to fix. No app/core production code is changed by this test branch.
After correcting the test's backup-URL comparison, `swift test --filter AppModel`
ran 19 model tests: 16 passed and three failed with four assertions. The full core
suite passed all 48 tests. The three failures are the regressions listed below;
all import, normal timing, export, corruption/retry, and exact-byte backup tests pass.
Rebasing the unchanged suite onto UI `5c14532` fixed the failed-reset regression:
48 core tests and 17 of 19 model tests passed, with the two stale-notice tests
still red. The coordinator then requested one additional corrupt-focus reset test;
the original regression assertions remain unchanged. No test relies on `chmod` or
user permissions to induce a failure. Cross-file crash atomicity remains outside
this suite; reported write/validation failure must preserve the affected values.

1. `AppModel.resetProgress()` (`Sources/LockInApp/AppModel.swift:196`, especially
   lines 200–201) saves a fresh focus record before attempting the state save.
   Reproducer: seed valid state, configure/start a 15-minute timer, advance the
   clock one minute, replace the state file with invalid JSON, then call
   `resetProgress()`. The model blocks storage and retains study history, but
   both its focus value and persisted timer are replaced with an idle 25-minute
   session, losing the prior timer UUID/deadline. Regression:
   `failedProgressResetDoesNotDiscardThePersistedActiveTimer`.
2. The error paths in `save`/`saveFocus` (`AppModel.swift:263` and `:274`) leave
   `notice` unchanged. Reproducer: successfully log study (or select a focus
   task), corrupt the respective saved file, then attempt another log (or start
   focus). The operation correctly fails, but the previous success text remains
   visible through `TodayView.swift:20`. Regressions:
   `failedStateSaveLeavesMemoryAndBytesUnchangedAndClearsSuccessNotice` and
   `failedTimerSaveLeavesTimerAndBytesUnchangedAndClearsSuccessNotice`.

The test branch remains stacked on `Pablomm12/feat-native-app` until the
coordinator retargets it. Final verification and the UI revision tested are
recorded in the pull request.

## Verification before final review

On UI parent `ee8a36c55b50e9ac4860953a929811475994e03d`, `swift test` passes
all 48 core tests and all 20 model tests. Both reset-failure regressions and both
stale-success-notice regressions are green. The three test source files are
unchanged from the 20-test run that still reproduced the stale notices; only
the production UI dependency changed. `git diff --check` also passes. No iOS
build or UI interaction coverage is claimed by these model tests.

## Final-review regressions

Two additional tests in `AppModelReviewRegressionTests` leave all earlier test
source files unchanged:

- `rejectedFocusRecordNeverReplacesTheSafeDefaultVisibleToViews` writes a sidecar
  with a valid nested 25-minute session but an outer duration of `Int.max`.
  Storage must block, retain both files byte for byte, and keep a safe default
  focus record visible to views. On UI `ee8a36c`, initialization assigns the
  rejected record before validating it (`AppModel.swift:73–74`), leaving an
  unsafe duration exposed to the focus panel's multiplication by 60. The test
  checks the safe value without performing the potentially crashing arithmetic.
- `recentDaysCountEachLogOnceAcrossSantiagoMidnightDSTChange` injects
  `America/Santiago`, now `2026-09-07T15:00:00Z`, and one 20-minute check-in at
  `2026-09-07T03:30:00Z`. The seven chart buckets must total 20 minutes and have
  unique, ordered calendar-day identities. On UI `ee8a36c`, adding one day to a
  shifted midnight creates overlapping ranges (`AppModel.swift:95–100`), so the
  chart counts 40 minutes while the summary reports 20.

The coordinator verified all **48 core and 22 app model tests** against the
prepared production fixes, published in UI `029e92f`. Both final-review
regressions pass without changing the original test sources. The model now
validates a local decoded focus candidate before publishing it; the panel also
bounds display arithmetic. Recent-day buckets use actual calendar intervals and
the same valid-log rules as the summary. This remains model evidence, not live
UI or signed-sandbox acceptance.
