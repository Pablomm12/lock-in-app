# Validated study backup restore engine

Settings now supplies JSON file selection, current/replacement comparison, explicit
replacement confirmation and validated AppModel reload for [issue #9](https://github.com/Pablomm12/lock-in-app/issues/9).
Canceling selection/review never applies the backup. Native dialog/sandbox/device
interaction acceptance remains separate from automated model/build evidence.

[Synthetic comparison render](images/restore.png) shows the read-only content in the
Paper theme; it is an offscreen layout capture, not a verified native picker or dialog.

## Format and limits

The optional additive `opportunities` field holds the complete local career pipeline, including closed records, notes, selected dates and evidence links. All record versions, unique identities, text/date bounds and HTTP(S) links are validated on decode/save/restore. The comparison includes **Career opportunities (all stages)** on both sides. Confirmation explicitly replaces them; a legacy backup missing the field restores nil and clears the pipeline. The exact prior state is retained in the dated rollback copy. Generic study-progress reset preserves opportunities. See [opportunities](opportunities.md).

`BackupRestore` accepts the JSON `AppState` already produced by `AppModel.exportData()`.
`StateStore.decode(_:)` shares the unchanged load-time checks: required schema 1 header
before payload decoding, full Codable decoding and existing semantic validation,
including the optional play ledger. Unknown schema-1 fields remain tolerated. Dates
use Foundation's default seconds since 2001 representation. Completions and logs may
refer to tasks from an earlier plan, as before; restore does not filter or reinterpret them.

The maximum incoming JSON, effective encoded replacement and current stored file is
**16 MiB (16,777,216 bytes)**. This is separate from the 2 MB Markdown source limit:
JSON includes accumulated study history. The selected-file API reads in chunks and
stops after at most limit + 1 bytes; it does not trust file-size metadata. The Data API
checks size before decoding (its caller has already allocated the Data). Encoding is
also checked during preview, so retaining local play data or formatting expansion
cannot produce an approved preview that already exceeds the limit. Large existing
files are preserved and refused, never silently truncated or recovered.

The app must use an app-owned store URL, never a selected backup/source URL. Local
regular files are accepted; directories, special files and symlinks, including broken
symlinks, are refused. `StateStore`'s preexisting load/save behavior is unchanged.
There is no network request. No source URL is retained in the preview, replacement,
receipt or export. Public error messages contain no filesystem/source paths. The
rollback receipt exposes only its generated filename, for a useful success message.

## Public contract

```swift
let restore = BackupRestore(storeURL: appOwnedStateURL)
let preview = try restore.preview(fileURL: selectedJSONURL)
// Alternative when selection already supplied bounded Data:
// let preview = try restore.preview(data: data)

// Show preview.current, preview.replacement and preview.retentionDescription.
// After explicit user confirmation and the app's final focus/storage checks:
let receipt = try restore.apply(preview, at: now())
// Publish receipt.state only after this returns successfully.
```

Both preview methods are synchronous and perform **no filesystem writes**, including
no parent-directory creation or rollback copies. Discarding the preview is cancellation.
The selected JSON may be moved/deleted after preview: commit uses the private validated
candidate, rather than reopening a mutable selected file. A preview cannot be publicly
constructed or modified and is bound to one standardized store URL. It retains the
exact expected current bytes (or absence), avoiding a hash collision/equality shortcut.

`BackupRestoreSummary` includes plan title, task count, union-completed current task
count, saved local completion-ID count (including previous-plan IDs), log count/total
minutes, available weeks, selected week and weekly goal. `current` is nil for an absent
store. `replacement` describes the effective candidate, not a reset or merged history.
The receipt includes the successfully reloaded `state`, injected `appliedAt`, and
optional `rollbackFileName`; missing prior state needs no rollback file.

Malformed, unsupported or semantically invalid incoming JSON is refused before
mutation, even when an invalid incoming play ledger would otherwise be superseded.
Existing unreadable, corrupt, invalid, unsupported or oversized state refuses restore
at preview and commit. Its bytes remain untouched. The user must first retry access
or choose the separate, explicit backed-up recovery flow; restore cannot bypass it.

## Play obligations are local

When current valid state has a `PlayBalance`, the replacement always retains that
exact value: active/paused timer, cycle marker, allowance, queued allowance, weekly
change timestamp, recovery boundary, credited intervals and last recovery timestamp.
The incoming ledger may be absent, older, fresh or already recovered; it cannot reset
the local obligation. A local play-only state change invalidates a pending preview.

When local state is missing, or is a legacy state with no play ledger, a valid incoming
ledger is retained as supplied. Restore never calls `settle`, `snapshot`, `creditWork`
or reconstructs recovery from imported logs. Study logs/completions are restored
exactly, and earn **no new play recovery**. Ongoing timer settlement after reload is
the normal app rule and must not replay historical work into recovery.

## Commit, rollback and failure boundaries

Commit checks the preview's store binding, injected date, current schema/semantics,
exact expected bytes, effective candidate validity and encoded size before writing.
Any current-byte change (including whitespace, logs, ledger, disappearance or a new
file) requires a refreshed preview. Invalid current state gets the explicit recovery
error instead of being treated as replaceable stale data.

For existing valid state, commit writes the original **bytes** into a new sibling file
named `state.restore-<UTC timestamp with milliseconds>-<UUID>.backup`. The timestamp
comes solely from the injected date. Exclusive creation refuses overwrite; repeated
restores with the same date retain distinct files. The engine writes Data rather than
copying a symlink, then rereads and verifies exact byte equality. Backup write/read/
verification failure aborts before replacing state. Completed copies and partial
failed-copy artifacts are left for inspection; the engine never deletes backups.

After verifying backup, it rereads/revalidates current state and checks bytes again,
then uses `Data.write(options: .atomic)` for state replacement. It rereads the state,
validates it and verifies both bytes and decoded value before returning a receipt.
Ordinary failed backup/replacement operations keep the original state, and a completed
rollback copy remains. If replacement returned successfully but reload/verification
fails, `.replacementUnverified` explicitly reports uncertainty: the store may contain
the replacement and the prior bytes remain in the rollback copy. The app must pause
further writes and retry loading; it must not publish success or blindly retry the old
preview. There is no automatic rollback after a completed replacement.

This follows `StateStore`'s **single-writer contract**. All state writers and restore
must share the AppModel/main-actor serialization, with no suspension between final
app checks and synchronous apply. `Sendable` describes value safety, not a filesystem
lock. The second equality check catches changes during backup creation, but another
process can still race after that check. This is not cross-process compare-and-swap,
an adversarial directory/link defense, a journaled database or an fsync/power-loss
durability guarantee. A crash during backup can leave a partial copy with original
state intact; a crash around atomic replacement can leave the old or new state and
the retained copy. Recovery must inspect/reload, not infer success from a filename.

## AppModel and Settings integration

AppModel owns one engine for its existing `storeURL`, and a pending immutable preview
wrapped in an identified `RestoreDraft`. Actions are `prepareRestore(fileURL:)`,
`cancelRestorePreview(id:)` and `confirmRestore(id:)`. Old sheet identities cannot
cancel/confirm a newer review. Settings uses one enum-driven sheet route for Markdown,
source refresh and restore, avoiding competing presentation modifiers. Preparing or
successfully applying restore clears the old source preview, not its saved connection.

1. Settings supplies a JSON file importer; a canceled picker does nothing. Acquire
   security-scoped access for the selected file as needed and release it after the
   synchronous bounded read. Do not persist a backup URL/bookmark.
2. Both prepare and confirm reject `storageBlocked` and `focus.hasStarted`. Recheck
   on confirm, including paused/completed-but-unlogged focus sessions; UI button
   disabling alone is insufficient. Clear stale success notices on failures.
3. Display current/replacement summaries and the full retention wording, with an
   explicit destructive replacement confirmation and a cancel action. No write
   occurs from selecting a file or showing preview.
4. Confirm performs the final app guards and synchronous `apply(preview, at: now())`
   on the same actor as other state mutations, without an intervening await. Publish
   only the receipt's reloaded state; clear the pending preview and derived caches
   as needed. Show the retained rollback filename on success.
5. Do not reset, delete, recreate or log the focus sidecar. Preserve an idle sidecar
   byte for byte. Do not rewrite source bookmarks/configuration or source metadata.
   Avoid `retryLoading()` if it invokes unrelated persistence; use the receipt state
   and independently validate existing app-side storage according to the model's rules.
6. Stale previews require a new review, never automatic replacement. Existing-state
   failures retain storage blocking/recovery affordances. Replacement/reload failures
   clear pending confirmation, report no success, and block writes until a successful
   reload; in particular, `.replacementUnverified` may follow a completed replacement.

Thirteen AppModel restore tests cover idle/first-launch restore, every begun focus state
(running/paused/finished/logged), focus starting between review/confirmation,
preview cancellation and old identities, sidecar/source preservation, stale source/play
state, invalid selection/current data, uncertain replacement blocking and repaired reload.
Imported logs never replay recovery. The combined source/restore tree passes 169 repository
tests (83 core + 86 app model) and both unsigned Apple builds. Four synthetic content
renders cover Paper/Night at 360/820-point widths. Independent full-feature review and
current-head CI remain merge gates; native dialogs, signed access and runtime acceptance
are not inferred from these tests or offscreen renders.

## Engine verification

`Tests/LockInCoreTests/BackupRestoreTests.swift` uses only temporary synthetic data.
It covers export/decode/history roundtrip, current/replacement summaries, read-only
preview/cancellation, selected-file lifetime, schema/semantic refusal, byte bounds,
exact independent rollback bytes, same-date unique copies, retained local play/
weekly edit limits, no historical recovery, stale byte/play state, corrupt/future/
invalid/unreadable/missing stores, sidecar/source isolation and write/read faults.
An internal filesystem seam injects disk-full, damaged/unreadable rollback, concurrent
writer and post-replacement reload faults reliably across CI permission environments;
normal paths still use real temporary files and atomic writes. It is not public API.

## Independent review follow-ups

A delayed Settings sheet dismissal is bound to the route and identity captured for that presentation; it cannot cancel a newer restore, source or Markdown review. Four permanent regressions exercise the actual production binding, including cross-route changes. Source Cancel also carries its own preview ID.

AppModel remembers when it has loaded or saved study data. If that known file disappears, restore refuses to treat the displayed progress as a fresh installation. Uncertain replacement requires a valid existing state on retry; missing data cannot silently publish starter state or remove a League obligation. Published state and write blocking remain until a valid reload or explicit recovery. Genuine never-saved first launch still restores normally. This knowledge is local to the running model, not a filesystem tamper-proofing claim.
