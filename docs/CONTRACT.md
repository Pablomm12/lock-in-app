# Integration contract for sprint 1

Shared public models are in Models.swift. Workers may extend types in new files.

Domain worker delivers:
- `PlanParser.parse(_ markdown: String) -> StudyPlan` (static, nonthrowing), handles ### W1 headings, tagged checkboxes, wiki links, duplicate stable IDs, five tracks and unknown-tag skips. Extra #lockin/#git/#oss/#portfolio aliases mapped sensibly or skipped with docs. No old-date enforcement.
- `StudyPlan.sample` synthetic starter plan, weeks 1 and 2.
- `ProgressSummary(state: AppState, now: Date = .now, calendar: Calendar = .current)` with `totalXP: Int`, `streak: Int`, `weeklyMinutes: Int`, `completedCount: Int`, `trackProgress: [Track: Double]` (fraction tasks completed in selected week; sourceCompleted counts).

Persistence worker delivers:
- `StateStore` struct, `init(url: URL)`, static `defaultURL: URL`, `load() throws -> AppState?`, `save(_ state: AppState) throws`. Atomic JSON, schema checks, never overwrite corrupt state silently.
- `FocusSession` value type Codable/Equatable/Sendable. `init(durationMinutes: Int = 25)`, `start(at: Date = .now)`, `pause(at: Date = .now)`, `reset()`, `remainingSeconds(at: Date = .now) -> Int`, `isRunning: Bool`, `isFinished(at: Date = .now) -> Bool`, `elapsedMinutes(at: Date = .now) -> Int`. Mutating start resumes a paused session. End-date-based timing, no accumulated per-second drift. No XP until explicitly logging a session.

UI worker delivers shared SwiftUI app files consuming above exact signatures. For isolated validation, compile UI only after domain dependencies merge; do not create duplicate stub types. UI manages @Observable @MainActor AppModel and persistence calls. Include Today/Plan/Progress/Settings, import Markdown file and paste, selected week, checkoff, manual log, timer logging, local history and JSON export. Handle errors visibly. Synthetic sample only. No date gates. Use safe platform conditions for iOS/macOS differences.

Coordinator owns Package.swift, Models.swift, docs, CI, Apple project/package and integration fixes.
