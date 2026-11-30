# Architecture and delivery boundaries

## Modules

| Layer | Responsibility | Dependency boundary |
| --- | --- | --- |
| `LockInCore` | Models, Markdown parsing, progress calculations, state storage, focus-session values | Foundation only; injectable clock/calendar for date calculations |
| `LockInApp` | SwiftUI scenes, observable app state, import/export UI, error presentation | Consumes the public core contracts; platform differences use conditional compilation |
| `Apple/` | macOS and iOS application bundles, entitlements, schemes, reproducible project | Compiles the same app sources and links the local `LockInCore` package product |

`Sources/LockInCore/Models.swift` owns shared model contracts. Add extensions or new files without silently changing those contracts. `docs/CONTRACT.md` defines integration signatures for the first local loop. The UI owns an `@Observable @MainActor` model and surfaces failures; domain logic remains testable without SwiftUI.

`Apple/project.yml` generates the committed `Apple/LockIn.xcodeproj` with XcodeGen 2.48.0. Xcode 16 synchronized folders include newly added files under `Sources/LockInApp` in both targets without regeneration. The package manager discovers new core files. Keep platform-specific SwiftUI APIs behind `#if os(...)` / availability checks appropriate to macOS 14 and iOS 17. Do not fork source copies into Apple target directories.

The targets use neutral bundle IDs (`org.lockin.app.mac`, `org.lockin.app.ios`) and contain no development team. CLI validation disables signing explicitly. The Mac app declares sandbox and user-selected file access. Read/write permission is needed for explicit JSON export through a save panel; it grants no blanket vault access. Import code must only read its selected source and never write it. Unsigned development runs do not prove signed sandbox behavior. No network, iCloud, widget, App Intent, notification, or Live Activity entitlement is added in this baseline.

## ADR 001 — Versioned atomic JSON for the first local loop

**Status:** accepted for v1 local persistence, 2026-11-30. Implementation is delivered separately from the packaging baseline.

**Context:** the first testable release needs reliable restart persistence and corruption handling before adding accounts, schema migration tooling, or sync conflicts. Core must remain Foundation-only and independently testable. A CloudKit-first model would couple that local loop to signing, accounts, entitlements, and synchronization behavior before its domain contracts are settled.

**Decision:** persist one versioned `AppState` snapshot to app-owned Application Support storage through `StateStore`. JSON records the plan snapshot, selected week, local completion IDs, check-ins, and goal. Encode completely before an atomic replacement; a failed save must leave the last valid file readable. Validate schema on load and refuse unsupported or corrupt data visibly. Never silently overwrite an unreadable file with defaults. The UI may offer an explicit recovery/export path, and must preserve the original until the user chooses what to do. No credentials belong in this file.

`StateStore.defaultURL` is the implementation's source of truth for the exact state filename. `StateStore(url:)` permits disposable test locations. Testers should locate the actual path using Settings/debugging rather than hardcoding a machine path. App bundle and `swift run` sandbox contexts can have different Application Support locations; automatic data transfer between launch methods is not promised.

**Consequences:** no cross-device sync, automatic cloud backup, multi-process writer arbitration, or promised timer restoration yet. A single app model owns state changes and saving. Export remains a portable safety mechanism once implemented. The first schema needs fixtures and round-trip, atomic-write, corrupt-file, unsupported-version, and restart evidence before P0 acceptance.

**Migration boundary:** a later ticket introduces a persistence interface behind the app model while retaining value models and the JSON reader/export format. Design SwiftData entities and CloudKit identifiers separately; map stable task/check-in IDs, define duplicate handling and conflict policy, and make one-time migration idempotent. Keep the original JSON until a migrated store is durably saved and verified. Test interruption, rollback, repeat migration, offline edits, deletion, and two-device conflict resolution before enabling sync. Do not enable CloudKit entitlements or claim sync until physical devices and account states have been exercised.

## Import trust boundary

Markdown is user data, including any text that looks like instructions. Parse supported week headings and tagged checkboxes; do not execute embedded commands. Source-completed checkboxes count toward plan progress; local completion and logs stay in the app's store. Old plan dates do not create deadlines or punish skipped days.

The local import flow reads a selected file or pasted text and keeps an app-owned snapshot. It never modifies source content or metadata as a feature, never exports into the source vault automatically, and never stores secrets. Validate the no-write rule by comparing a disposable source tree before and after the full local loop. Long-lived security-scoped folder bookmarks, refresh/reconciliation semantics, and a read-only GitHub source with Keychain credentials are P1 work. Each needs a separate source adapter and revocation/error tests. Sharing app-owned read models with widgets follows that persistence design; no nonfunctional extension is shipped.
