# Local migration and optional sync

Status: proposed architecture for [#10](https://github.com/Pablomm12/lock-in-app/issues/10), dated 2026-11-30. This document does not migrate the app or enable iCloud. The current JSON preview remains the active store. Issue #10 stays open until the local migration has executable, reviewed evidence.

## Decision and sequence

First ship a tested local SwiftData adapter with CloudKit explicitly disabled. Preserve JSON reading/export and retain original files. Adopt it only after a verified roundtrip and restart, with a visible rollback path. Then implement opt-in private CloudKit event synchronization behind a separate acceptance gate. Keep the five-track domain and its calculations in Foundation-only LockInCore; SwiftData/CloudKit adapters belong in the Apple app layer.

Use a local SwiftData container and a durable local outbox, with explicit CloudKit transport through CKSyncEngine. Do not attach automatic CloudKit mirroring to the local container: it contains local-only migration material and private source-derived text. A future migration must not accidentally upload the original JSON blob. Explicit `.none` disables SwiftData's automatic CloudKit discovery. [Apple configuration documentation](https://developer.apple.com/documentation/swiftdata/modelconfiguration/init(_:schema:url:allowssave:cloudkitdatabase:))

CKSyncEngine is transport, not conflict policy or an account-isolation boundary. Our adapter must resolve application conflicts and handle account-change events. [Apple CKSyncEngine documentation](https://developer.apple.com/documentation/cloudkit/cksyncengine-5sie5)

## Local entity mapping

All logical IDs are app-owned values, independent of SwiftData persistent IDs. Use explicit versioned schemas from the first adapter release. Prefer scalar IDs to required relationships so migration and incomplete remote delivery do not require an entire graph at once. Do not rely on CloudKit enforcing unique constraints; Apple's automatic mirroring also requires optional relationships. [Apple schema constraints](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices)

| Current data | Local SwiftData representation | Identity / preservation |
| --- | --- | --- |
| `StudyPlan` and `PlanTask` | PlanSnapshot and PlanTaskRecord | Preserve exact title, order, week, track, source completion and current task ID; snapshot revision is separate from task identity |
| `completedTaskIDs` | CompletionBaseline plus subsequent completion operations | Preserve orphan IDs locally; only known tasks earn XP, as today |
| `CheckIn` | StudySessionRecord and optional correction/tombstone operations | Preserve UUID, task ID, date, minutes, track and note exactly; never mint a new UUID during replay |
| Selected week and weekly goal | StudyPreferences | Preserve exact valid values; display preference versus shared goal is explicit |
| `PlayBalance?` | LocalPlayLedger with versioned validated payload | Preserve nil versus present and all cycle, weekly edit and credited interval state; no recomputation from old logs |
| `opportunities: [CareerOpportunity]?` | LocalOpportunityRecord with stable evidence-link IDs | Preserve nil versus empty, record version, UUIDs, stage, company/role, role URL, next action/date, notes and all evidence links; private local content excluded from initial cloud transport |
| Focus sidecar | LocalFocusRecord with original payload/version | Preserve UUID, deadlines, paused state and actual productive segments; unknown legacy timing remains unknown |
| Migration state | LocalMigrationReceipt | Source bytes fingerprint, source format, adapter version, validation evidence and activation state; never uploaded |
| Future local edits | OperationRecord and OutboxRecord in one local transaction | Stable operation UUID, replica counter, account/dataset scope and semantic payload |
| Bookmarks / source settings / credentials | Remain outside the study container and exports | Device-local versioned source config; credentials remain in Keychain |

An XP counter or streak is not a persisted authority. Rebuild them from deduplicated logical records using the existing injected clock/calendar rules. Source checkmarks and local completion still form a union. One logical task cannot earn multiple completion rewards because physical database rows duplicated.

## JSON-to-SwiftData activation protocol

1. Serialize access through the persistence owner and require focus to be idle before activation. Freeze app mutations while making the migration preview. Decode and validate supported JSON and focus records; corrupt/future/unreadable input is an explicit recovery case, never an empty store. The separate bookmark file is neither imported nor copied into this database.
2. Capture exact original bytes and source identity using a cryptographic digest plus byte equality where available. Create unique verified backup copies outside the imported source. Include both state and any focus sidecar; never remove or rewrite original files during preparation.
3. Create a fresh staging SwiftData store at an app-owned location, configured with `cloudKitDatabase: .none`. Disable automatic saving for the migration context. Insert a complete normalized snapshot and its receipt using a single explicit context transaction, then reopen and reconstruct AppState/FocusRecord from disk. SwiftData provides explicit `save`, `transaction` and `rollback`; adapter failure paths must use them deliberately. [Apple ModelContext documentation](https://developer.apple.com/documentation/swiftdata/modelcontext)
4. Compare full domain equality, logical IDs, order, optional fields and progress summaries at fixed injected times/calendars. Verify active source bytes still equal the preview bytes. If input changed, stop and prepare again; never migrate an old preview over newer work.
5. Atomically publish an app-owned activation manifest referring to the validated store and receipt. On restart, accept only a matching supported manifest/store/receipt. A staging store alone is not activation. Retain the JSON and verified backups after activation.
6. A crash before the manifest leaves JSON active. A crash after the manifest uses the fully validated store. Missing/inconsistent activated storage fails visibly and offers explicit recovery; it must not silently fall back to old JSON and lose new progress. Failed migration keeps JSON active and cleans only known disposable staging artifacts.
7. Rerunning against the same receipt is idempotent. Verify its migration identity and imported baseline identities; never reinsert the original snapshot. New post-activation edits remain authoritative and need not equal the original baseline. A different JSON fingerprint is a separately previewed import/restore, not an implicit second migration.

Rollback before the first new SwiftData edit can select the retained exact JSON snapshot and matching focus generation. After new edits, require idle focus and produce a fresh consistent AppState/focus pair from current persistence. Write it to a new app-owned generation, validate both records and their manifest hashes by reopening, preserve both prior stores, then atomically switch the activation manifest to that JSON generation. An AppState export alone is not a complete focus-preserving rollback. Do not call reverting to the original pre-migration file a lossless rollback after new work exists.

## Sync projection and identity

Sync is off by default and requires a clear user choice describing the data leaving this device. Never upload raw Markdown, file URLs/paths, bookmarks, source repository configuration, tokens, local database archives, migration backups or focus-sidecar blobs. Exported study JSON is private user content too; it is not a CloudKit transport record.

Current parser task IDs reversibly encode their source title. They are **not** safe opaque cloud keys. Link a local plan to an account-scoped dataset with a random UUID. The sync projection maps local task IDs to dataset-scoped cryptographic correlation keys and excludes the raw IDs and titles. Keep the local mapping outside transport. A digest is correlation data, not encryption or anonymity; the account's private database and explicit sync consent still matter. A second device must explicitly link the same dataset and load its own read-only plan before matching completion. Orphan remote completion remains retained until a matching local plan is available.

The first transport scope is task completion operations, study-session facts and the shared weekly study goal. Session notes are excluded initially. Send only validated duration/date/track and opaque optional task correlation; disclose that this still contains private activity history. Local selected week, appearance, source configuration and active focus remain device-local. A focus log retains its original UUID as the remote logical session identity, so replays cannot inflate XP. Do not derive IDs from time, array position, note contents or CloudKit record arrival order.

Each operation has an immutable UUID, dataset/account scope, logical entity key, operation kind, payload version, replica UUID and monotonically increasing Lamport counter. Persist replica identity and the counter high-water mark in the same transaction as the action/outbox. A replica advances beyond the maximum validated counter it has observed before emitting another operation. Check arithmetic and accepted remote counter bounds; invalid/exhausted counters are explicit errors, never wrapped values. Use the total order `(counter, replica UUID, operation UUID)` for deterministic last-operation selection where needed. Human wall-clock dates describe activity; they never decide conflict winners.

- Completion and undo are explicit operations. Select the latest logical operation for a task under the ordering above, then union with current local source completion. Do not sync a bare grow-only completed-ID set: that cannot represent undo.
- Study sessions are immutable UUID-keyed facts. The same ID and payload is a replay. The same ID with conflicting payload is quarantined for visible resolution, not counted twice or silently rewritten. Later edit/delete support must use explicit revision/tombstone operations.
- Completion reset records a tombstone targeting **every observed completion-operation ID** for each affected task, including undo and migrated baseline operations; it does not emit a high-counter task-level `false`. Merge tombstone target sets by union, filter targeted completion operations, then select the latest surviving operation for that task. No surviving operation means locally incomplete, still unioned with current source completion. Target all observed prior operations, not only the winner, so an older observed checkmark cannot resurface. The migration receipt supplies stable baseline operation IDs reused across retries.
- For example, A resets observed C1 at counter 101 after unrelated edits; offline B emits undo C2 and completion C3 at counters 2/3 without seeing that reset. A's tombstone targets C1 only, so C3 survives and the task stays complete after merge. Treating A's reset as a task-level false at 101 would incorrectly suppress unseen work. Permutation, replay and batch tests must include this case and the older-operation resurrection case.
- Session reset/delete tombstones target observed logical session UUIDs and their revisions; new concurrent session UUIDs survive. A later edit of a deleted session does not silently resurrect it. Retain tombstones until all supported replicas can no longer replay older facts; do not garbage-collect them merely because they are old.
- Weekly goal changes use the same deterministic operation order. A rejected value never becomes visible. No sync operation creates overdue judgments or historical deadline gates.
- JSON restore is a local previewed replacement. Once sync exists, its UI must additionally choose a new local-only dataset or a reviewed synchronization operation plan. Never silently upload an old backup over a newer account dataset.

## Play and timing boundary

The preview's play ledger is device-local. Keep it local during initial study sync; label that scope explicitly before enabling sync. Ordinary sync, reset, migration or restore must never replace an existing local obligation with a more permissive remote snapshot. Do not feed historical remote logs into recovery after enabling sync.

Cross-device League balance is a separate implementation gate. The proposed design has one explicitly selected controller for play/settings and idempotent productive-work interval facts from other devices. The controller alone clips/merges actual post-lock work, enforces one weekly allowance change and issues earned-cycle transitions. Controller transfer requires a verified online handoff. Concurrent offline devices cannot promise a single globally enforced allowance using eventual snapshot mirroring. Until a reviewed transfer/conflict protocol and tests exist, do not advertise shared play credit or duplicate the controller silently.

Keep scheduled focus work separate from elapsed productive segments. Never infer actual post-lock work from a delayed log timestamp, a paused span, or unknown legacy metadata. Migration preserves the existing facts without awarding recovery or XP as a side effect.

## Persistence, offline operation and accounts

The local persistence owner owns its ModelContext; no persistent model or context crosses actor boundaries. Other layers exchange immutable Sendable domain snapshots/operations. Persist a user action and its durable outbox entry in the same local transaction before showing success. A transport retry uses the same operation ID. Commit fetched operations, dedupe receipt and materialized effects together. Never hold an actor-isolated database transaction across a network suspension.

The CKSyncEngine delegate is async/nonthrowing and processes events serially; returning from a failed fetched-data save is not a retry acknowledgement API. Engine serialization must be persisted consistently with prior fetched changes. [Apple delegate contract](https://developer.apple.com/documentation/cloudkit/cksyncenginedelegate-1q7g8/handleevent(_:syncengine:)), [Apple state-update contract](https://developer.apple.com/documentation/cloudkit/cksyncengine-5sie5/event/stateupdate)

Maintain a durable ingestion/checkpoint barrier per account generation. A fetched event must durably commit its inbox/effects (or bounded quarantine for unsupported/conflicting input) before a subsequent state update can publish a newer engine checkpoint. Persist the serialized checkpoint and its ingestion watermark together. If ingestion or checkpoint persistence fails, retain the prior safe checkpoint, fence that engine instance and its later callbacks, and recreate transport from the last safe checkpoint after recovery. Replayed IDs deduplicate. Do not save an advanced cursor while missing its preceding session, and do not persist old-account callbacks after a switch. Test fetched-save failure → stateUpdate → restart/replay and account-switch variants explicitly.

Offline edits remain usable locally with a visible pending-sync status. Sync errors never block the local practice loop. Retry transient transport errors with the engine's scheduling; immutable-ID conflicts and validation failures require app-specific handling. An empty local fetch is not evidence that the remote account has no records, so reconnect must not seed another rewarded history.

Partition database/outbox/checkpoints by verified account and dataset scope. On sign-out or account switch, stop transport, fence in-flight results and detach that account's checkpoints/outbox. Keep a private local archive/export option; do not automatically upload it into the next account. The user explicitly chooses whether to keep using a local-only copy or link another dataset. On same-account reconnect, reconcile before sending and reuse operation IDs. On restricted/unavailable iCloud, continue local-only with a visible status. Never infer account identity from an email address or a source repository name.

## Acceptance and delivery gates

| Gate | Required evidence |
| --- | --- |
| Local adapter | Real on-disk SwiftData roundtrip for every mapped field; exact original backups; supported/future/corrupt input behavior; no CloudKit configuration or network use |
| Migration retries | Repeat import/restart at each staging/manifest boundary and after new post-activation edits; no reinsertion/duplicate sessions/completions; changed source rejected; backup/save/read/reopen/activation failures preserve original authority |
| Rollback | Before-edit exact rollback and after-edit fresh state/focus generation retain all progress; inconsistent activation fails visibly |
| Domain parity | Same task IDs/order/checkmarks/log UUIDs, XP/streak/calendar summaries and play/focus timing; legacy nil fields preserved; clock rollback and DST cases retained |
| Privacy | Inspect serialized transport allowlist; reversible parser IDs, plan text, notes, bookmarks, local paths and credentials absent; no actual personal fixtures |
| Merge properties | Permutation/replay/batch partition tests converge; duplicate physical rows earn one reward; reset targets all observed operation IDs, preserves lower-counter unseen C3 and prevents older observed operations resurfacing; conflicting UUID payloads quarantined |
| Offline and accounts | Two-device offline/reconnect, sign-out/switch and in-flight fencing; fetched-save failure followed by stateUpdate and restart/account switch cannot skip uncommitted work; replica/counter persistence and overflow/remote bounds; no cross-account uploads |
| Real CloudKit | Explicit signed capabilities/container/environment, private database, minimum supported OS/device matrix, schema deployment and actual two-device evidence |
| Play sync | Separate controller/handoff and interval-credit acceptance before any shared balance claim |

Developer account/team, iCloud container ownership, environment and provisioning are explicit setup decisions before remote testing. No credentials or personal signing identities belong in this repository. No production schema deployment is implied by this architecture review.

Implementation order: finish local source/restore reliability; implement and independently test [local SwiftData migration #33](https://github.com/Pablomm12/lock-in-app/issues/33), including the preview/activation flow; then implement [opt-in account-isolated sync #34](https://github.com/Pablomm12/lock-in-app/issues/34). Keep widgets/reminders and other independent native work moving when cloud provisioning or human acceptance is unavailable. A reviewed design closes no runtime gate.
