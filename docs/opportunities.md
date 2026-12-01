# Local career opportunities

Open **Today → Career opportunities → Open opportunities** to keep a private, manual pipeline on this device. The five main destinations remain Today, Plan, Progress, Play and Settings. The pipeline starts empty, including when exploring the fictional starter plan.

Save a company and role, choose Saved, Preparing, Applied, Interview or Closed, and optionally add a role URL, next action, date, notes and project evidence links. Search company, role, next action or notes; choose a stage from the counts or the native filter. Open a record to edit it or change stage. **Close and archive** retains everything; select another stage to reopen. Deletion requires explicit confirmation and removes that record's notes and links. Canceling an editor discards its working copy after confirmation.

The next-actions area shows today's actions, future plans, earlier plans, then undated actions. Earlier dates remain usable and have no overdue penalty. Closed records remain searchable but leave the next-actions area. Dates and action ordering use the injected clock and calendar; reading them never saves or rewards activity. CRUD, stage changes and archiving earn no XP or League recovery.

Links use HTTP or HTTPS with a nonempty host, no username/password and a maximum of 2,048 UTF-8 bytes. Evidence links have stable UUIDs and user-authored titles. Only an explicit **Open role** or evidence-link button opens a browser. There is no scraping, preview fetch, remote application, messaging or background visit.

## Persistence and validation

`CareerOpportunity.swift` is Foundation-only. `AppState.opportunities` is optional additive schema-1 state: missing legacy fields decode as nil, an explicitly empty array stays empty, and the starter state contains no opportunity records. Every record has an app-owned UUID and version 1. Editing and relaunch preserve record/evidence identities. Unknown record versions, unknown stages, duplicate IDs, invalid links and malformed dates fail validation before publication or overwrite.

Bounds: 1,000 records; company 120 characters; role 160; next action 500; notes 10,000; 20 evidence links per record, each with a required title up to 120 characters. Company and role must contain visible text. Unsupported control characters are refused. Optional dates must be finite and within years 1–9999; they may be earlier or later than today.

`AppModel` remains serialized on MainActor. CRUD validates a proposed copy, then uses the existing atomic mutate/save path. An unsuccessful save retains the old visible records, clears success and pauses writes. Previously known missing saved data is protected rather than treated as first launch. Invalid editor input leaves the editor available for correction. Recovery and retry remain in Settings.

All app windows share that model. Existing-record saves must provide the exact record captured when the editor opened; creation explicitly provides no baseline. If another window changes the same opportunity, a save is refused before writing, even when both actions share the same clock time. The editor retains its working copy and shows an inline explanation: copy any unsaved text you want to keep, choose **Return to opportunities…**, confirm discarding this window's edits, then open Edit on the latest record. A deleted record cannot be recreated by its old editor. Changes to other opportunities do not invalidate this edit and remain preserved.

Deletion confirmation also retains the full record that was reviewed. Changed or removed content makes that confirmation stale: deletion is refused, saved bytes remain unchanged, and the user must review the current details and choose Delete again. Neither stale edits nor stale confirmations block otherwise valid storage or earn rewards.

Snapshot import, connected-source refresh, study-progress reset, focus and League accounting preserve opportunities. The app never writes to imported Markdown. The independent source config stays outside records and exports. Records are private local content; cloud transport remains off.

## Export and reviewed restore

Private JSON exports include all opportunities, notes and evidence links, including closed records. Restore compares **Career opportunities (all stages)** for current and replacement data and explicitly discloses replacement. Restoring a legacy backup with no opportunities clears the pipeline to nil. The prior complete state is retained as an exact dated rollback copy before replacement. Existing local League obligations, focus sidecar and source connection remain protected. Imported records/logs create no rewards. See [backup restore](backup-restore.md).

## Evidence and remaining acceptance

Synthetic automated regressions cover legacy nil/empty decoding, complete Codable roundtrips, bounds, unsafe links, invalid/future/duplicate data, CRUD, every stage, closed retention/reopening/deletion, relaunch, editor identity/cancellation, failed saves, disappearing saved files, import/reset/export/restore retention and clock/calendar ordering. The original 169 tests remain unchanged.

The review follow-up adds six permanent regression tests for shared-model multi-window stage/evidence conflicts, changes at the same clock time, stale deletion, deleted editors, valid unchanged edits, creation identity and edits to other opportunities. All 191 tests pass (91 core + 100 app model). Four additional offscreen Paper/Night 360/880-point renders inspect the inline conflict state; the [narrow conflict editor](images/opportunity-conflict.png) is a representative synthetic capture.

Inspect empty, populated, editor and detail layouts at 360/880 points in Paper/Night. The offscreen captures verify layout only. Native sheet/dialog interaction, keyboard/VoiceOver speech, live browser opening and iPhone runtime/Dynamic Type acceptance remain part of [#22](https://github.com/Pablomm12/lock-in-app/issues/22); generic Apple builds do not establish those results.

Representative synthetic captures: [Paper board](images/opportunities.png), [narrow Night board](images/opportunities-night.png), [narrow editor](images/opportunity-editor.png), [empty pipeline](images/opportunities-empty.png).
