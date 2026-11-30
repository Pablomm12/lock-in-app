# Local state and focus timing

Sprint 1 uses Foundation-only, versioned JSON on the device. `StateStore.defaultURL`
resolves the current user's Application Support directory and appends
`LockIn/state.json`; it never uses an imported plan or vault as a storage destination.
Tests and alternate environments can inject a URL with `StateStore(url:)`.

## State format and validation

The JSON is an encoded `AppState`, with a required top-level `schemaVersion: 1`.
Dates use Foundation's default Codable representation: seconds since
2001-01-01 00:00:00 UTC. JSON is pretty printed with sorted object keys; set and
array ordering is not canonicalized. Unknown fields in schema 1 are tolerated.

Both load and save validate positive selected/task weeks, nonnegative weekly goals
and check-in minutes, finite check-in dates, nonempty task IDs/titles, and unique
task/check-in IDs. Total check-in minutes must fit in `Int`. Optional check-in task
IDs and completed task IDs must be nonempty, but can refer to a previous plan so
replacing an import does not invalidate history. An empty plan, zero goal, zero-minute
check-in, and selected week absent from the current plan are supported.

`load()` returns `nil` only for an absent file. `StateStoreError` distinguishes:

- `unreadable`: the entry cannot be read, including directories and broken symlinks.
- `corrupt`: malformed JSON, missing schema, or fields that cannot decode as `AppState`.
- `unsupportedSchemaVersion`: a schema other than 1, checked before decoding the payload.
- `invalidState`: decoded or proposed state violates an invariant.
- `writeFailed`: encoding, parent-directory creation, or atomic file replacement fails.

Save validates its proposed state and reads any existing file before writing. It
refuses to overwrite unreadable, corrupt, invalid, or unsupported existing state.
After validation it creates parent directories and uses `Data.write(options: .atomic)`
to replace the file, so readers see the previous complete document or the new one.
This is a single-writer design: the app must serialize operations on the same URL
(for example, through its main-actor model). Atomic replacement does not provide
cross-process locking, conflict detection, a backup, or a power-loss durability guarantee.

The UI should surface errors and retain the original file. Recovery requires an
explicit user action: export/copy the original, repair it, move it aside, or choose a
different destination. Starting with a sample plan must not silently replace a bad file.
This API has no automatic reset, migration, vault write, or network operation.

## Focus sessions

`FocusSession` is an independent Codable, Equatable, Sendable value. Its JSON contains
`durationMinutes`, `remainingTime` in fractional seconds, and an optional `endDate`.
The shared `AppState` contract does not currently include a focus session; a caller can
encode it separately or add it in a later, explicitly versioned state migration.

Start sets an end date, resume uses the paused seconds, and pause captures the exact
remaining interval. Time spent asleep or with no UI ticks still counts. Remaining
display seconds round up; elapsed minutes round down and never exceed the duration.
Sub-minute work earns zero elapsed minutes. The session itself never adds check-ins
or XP: logging remains an explicit UI action.

Nonpositive durations become zero; extreme positive durations saturate at
`Int.max / 60` minutes so multiplication and integer conversion cannot overflow.
Zero-duration and completed paused sessions remain finished until reset. Starting a
scheduled session is always a no-op, including after its deadline; pause after the
deadline records completion permanently. Reset returns the original duration without
starting. `isRunning` means an end date is scheduled; use `isFinished(at:)` to detect
completion, then pause to clear the running marker. Decoding rejects invalid durations,
remaining intervals, and nonfinite dates instead of silently repairing a session.

All time-sensitive methods accept a date for deterministic tests. The countdown follows
the system wall clock: a forward jump can complete it, and a backward jump can delay
it, but remaining time is capped at the last start/resume budget and elapsed time is
never negative. A nonfinite input date leaves the session unchanged and reports its
last saved budget. An unrepresentable deadline prevents starting. Monotonic timing
across clock corrections is outside this persisted end-date design.

## Later migration

SwiftData/CloudKit is a later milestone, not implemented in sprint 1. A future migration
must retain/export the original JSON, explicitly recognize schema 1, validate it, and
commit the new store successfully before changing the active storage backend. Cloud
identity, sync conflicts, retry behavior, offline operation, and adding timer state
need their own schema and integration tests. Imported Markdown remains read-only.
