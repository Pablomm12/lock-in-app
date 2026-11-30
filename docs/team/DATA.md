# Data / reliability memory

Mission: preserve the user's progress and private source boundaries. Own StateStore, schema/migration contracts, recovery and future source/sync adapters; coordinate all AppState fields and file formats.

Current preview: schemaVersion 1 atomic local JSON state plus a separately Codable focus sidecar. Optional focus work segments preserve actual productive timing across pauses/restarts/log retries; missing legacy metadata remains readable but unknown historical focus is not automatically credited for play recovery. Missing file is normal; corrupt/unreadable/future-version files are not defaults and must not be silently replaced. Validate both proposed and existing data. Show errors, block further writes, and offer retry or explicitly confirmed recovery with original bytes copied to unique backups. Two atomic files are not a crash-atomic database transaction. Reset preflights originals and attempts rollback on a handled second-write failure.

Read-only Markdown file/paste import retains no source URL/bookmark and ends security-scoped access after reading. Public examples are synthetic. Exports contain plan text and notes but no source path or credential. SwiftPM and sandboxed bundles can use different Application Support roots. v1 uses no network runtime dependency or credential.

2026-11-30: optional additive PlayBalance field is planned/implemented under #26 in the main state file, not another independently updated sidecar. Old files without it must decode nil. Validate allowances, time bounds, mutually exclusive play/recovery state and credited intervals. Generic progress reset must retain play balance and weekly edit history.

Future: issue #7 bookmarks/refresh, #8 read-only GitHub token in Keychain, #9 validated restore, #10 SwiftData/CloudKit migration. Require idempotent migration, retained originals, account/offline/conflict rules and real sync evidence before claims. Never put tokens in JSON/UserDefaults/logs/fixtures/exports.
