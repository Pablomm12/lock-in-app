# Read-only local source connection

On macOS, Settings → Local source → Connect Markdown selects one Markdown plan file. Lock In reads it using the file picker's security scope and previews the parsed snapshot. Connect and apply explicitly saves the connection and applies that reviewed snapshot. Cancel keeps the current plan and connection. Existing Choose Markdown and Paste a plan actions remain snapshot imports on both Mac and iPhone.

The plan remains a local snapshot. After a restart, the saved connection is available for Preview refresh; launch never automatically reads or replaces the plan. Review the added and removed tasks, changed source checkmarks, title and full incoming task list, then explicitly apply. Edits to the source while reviewing are included only in a later refresh. Importing a different snapshot cancels a pending source preview but retains the connection for future reviewed refreshes.

## Private access and storage

The macOS adapter creates an app-scoped bookmark with both `withSecurityScope` and `securityScopeAllowOnlyReadAccess`, and resolves without presenting background permission UI. The bundle includes the app-scoped bookmark entitlement. The existing user-selected read-write entitlement is retained for user-chosen JSON export destinations; source operations open files for reading only. See Apple's [read-only bookmark option](https://developer.apple.com/documentation/Foundation/NSURL/BookmarkCreationOptions/securityScopeAllowOnlyReadAccess).

The bookmark is capability data. It is stored only in a separate device-local Application Support config beside the app's state, with a `.source.json` suffix and owner-only file permissions. Its schema version is 1, its only payload is bookmark data, and both the record and bounded config input are validated. No bookmark, resolved URL or source path is added to AppState, focus storage, JSON exports, fixtures, diagnostics or telemetry. There is no source telemetry or network integration. A bookmark can internally contain a location; do not publish or share the private config.

Every successful `startAccessingSecurityScopedResource()` is paired with a stop, including read, decode and bookmark-creation failures. A denied start does not read the file or call stop. No scope is held while reviewing. Refresh checks for stale bookmarks before accessing the file and requests explicit reselect rather than silently renewing a grant. The adapter exposes no source-writing operation.

Config and study state are separate atomic files, not a crash-atomic transaction. On first connect/reselect, the validated private config is saved before applying the reviewed plan. If the subsequent study-state write fails or the app exits between writes, the connection may already be saved while the old plan remains; the UI explains a handled failure, and a later refresh must be reviewed again. Config-save failure leaves the current plan unchanged and does not block ordinary study logging. Explicit reselect may replace malformed or unsupported config; merely loading or refreshing never overwrites it.

## Reconciliation and failure behavior

- Applying refresh preserves check-ins, notes, weekly target, focus state and all League balance obligations. It keeps the selected week when present in the incoming plan, otherwise selects its first week.
- Local completion IDs survive only when the task ID still exists. IDs encode normalized title, week, track and duplicate occurrence, so renaming or moving a task is shown as removal plus addition. Source checkbox changes retain identity. Source-only completion follows the reviewed source checkbox; a matching local checkmark continues to count as complete.
- Removed tasks' study logs stay in history. Removed tasks' local checkmarks are dropped. Current local checkmarks are reconciled at apply time, including changes made while reviewing.
- Missing, revoked, denied or stale access offers retry/reselect/disconnect. Invalid UTF-8, files larger than 2,000,000 bytes, non-file URLs, directories and plans with no recognized tasks cannot replace a valid plan. Reads request at most 2,000,001 bytes before enforcing the limit.
- Source errors are separate from study-storage errors and never block normal local study logging. Underlying source errors are mapped to fixed messages so private locations cannot appear in errors.
- Disconnect explicitly removes only the private connection, retaining the plan, local progress, study history, focus and League balance. Reset progress and backup/recovery do not delete the connection or touch the source. A malformed config directory is never recursively deleted.

iOS retains file/paste snapshot import. Persistent macOS bookmark creation/resolution and source controls are platform-gated. Private GitHub import is issue #8; validated restore is issue #9. Neither is implemented here. Future restore must preserve the separate device-local connection and existing play-ledger obligations.

## Evidence and remaining acceptance

The repository tests use synthetic temporary Markdown/config files and injected bookmark/access boundaries. They cover balanced access on failure, corruption, revoked/stale connections, restart, reviewed-snapshot application, reconciliation, export exclusion, independent study logging and source byte/modification-time preservation. Native bounded reads and config round-trips are exercised against temporary files; permission and bookmark responses are injected. macOS and generic iOS compilation establish platform availability only.

Issue #22 remains the gate for actual native dialogs/cancellation, a signed sandbox connect → quit → relaunch → refresh, revoked grants, VoiceOver/keyboard operation, and iPhone runtime/text scaling. Unsigned builds and injected tests do not prove native sandbox persistence. Use a disposable synthetic plan, record its digest and modification time before and after connect/refresh/disconnect, change it externally, confirm preview/cancel/apply behavior, and verify study logging after deleting or moving the source. Do not use the only copy of a personal plan for fault injection.
