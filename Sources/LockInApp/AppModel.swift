import Foundation
import Observation
import LockInCore

enum AppPage: String, CaseIterable, Identifiable {
    case today = "Today", plan = "Plan", progress = "Progress", play = "Play", settings = "Settings"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .today: "sun.max"
        case .plan: "square.grid.2x2"
        case .progress: "chart.xyaxis.line"
        case .play: "gamecontroller"
        case .settings: "slider.horizontal.3"
        }
    }
}

struct AppIssue: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

struct RestoreDraft: Identifiable {
    let id = UUID()
    let preview: BackupRestorePreview
}

private enum ResetError: LocalizedError {
    case restoreBackup
    var errorDescription: String? {
        "The prior study state was preserved in a .reset.backup file beside app storage because rollback could not finish. Restore that copy before retrying loading."
    }
}

private enum KnownStateError: LocalizedError {
    case missing
    var errorDescription: String? {
        "Previously saved study data is missing. Your displayed progress is kept. Restore file access or explicitly back up and recover; this is not a new installation."
    }
}

/// The timer ID is also its check-in ID. A successful log is idempotent after relaunch.
struct FocusRecord: Codable, Equatable {
    static let durations = [15, 25, 45, 60]
    var id = UUID()
    var session = FocusSession(durationMinutes: 25)
    var duration = 25
    var track = Track.agentic
    var taskID: String?
    var hasStarted = false
    // Optional so pre-feature focus sidecars remain readable. Unknown historical
    // timing is not automatically credited toward a future play recovery.
    var productiveIntervals: [WorkInterval]?
    var productiveStartedAt: Date?
    var productiveDeadline: Date?

    // Keep rendering bounded even if a future code path receives rejected data.
    var displayDuration: Int { Self.durations.contains(duration) ? duration : 25 }
}

struct StudyDay: Identifiable {
    let date: Date
    let minutes: Int
    var id: Date { date }
}

@Observable @MainActor
final class AppModel {
    private(set) var state: AppState
    private(set) var focus = FocusRecord()
    private(set) var storageBlocked = false
    private(set) var storageMessage = ""
    private(set) var notice: String?
    private(set) var restoreDraft: RestoreDraft?
    private(set) var sourceConfigured = false
    private(set) var sourceMessage: String?
    private(set) var sourcePreview: LocalPlanPreview?
    var issue: AppIssue?
    var page: AppPage = .today

    @ObservationIgnored private let store: StateStore
    @ObservationIgnored private let storeURL: URL
    @ObservationIgnored private let focusURL: URL
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let restoreEngine: BackupRestore
    @ObservationIgnored private var expectsSavedState = false
    @ObservationIgnored private let sourceStore: LocalSourceStore
    @ObservationIgnored private let sourceAdapter: LocalPlanSource
    @ObservationIgnored private var sourceRecord: LocalSourceRecord?

    init(url: URL = StateStore.defaultURL, now: @escaping () -> Date = { .now }, calendar: Calendar = .current,
         sourceURL: URL? = nil, sourceAdapter: LocalPlanSource = LocalPlanSource(),
         restoreEngine: BackupRestore? = nil) {
        storeURL = url
        focusURL = url.deletingPathExtension().appendingPathExtension("focus.json")
        store = StateStore(url: url)
        self.now = now
        self.calendar = calendar
        self.restoreEngine = restoreEngine ?? BackupRestore(storeURL: url)
        sourceStore = LocalSourceStore(url: sourceURL ?? url.deletingPathExtension().appendingPathExtension("source.json"))
        var protectedAdapter = sourceAdapter
        protectedAdapter.reservedURLs += [url, focusURL, sourceStore.url]
        self.sourceAdapter = protectedAdapter
        state = AppState(plan: .sample)
        do {
            if let saved = try store.load() { state = saved; expectsSavedState = true }
            if FileManager.default.fileExists(atPath: focusURL.path) {
                let decoded = try JSONDecoder().decode(FocusRecord.self, from: Data(contentsOf: focusURL))
                try validateFocus(decoded)
                focus = decoded
            }
        } catch {
            if error is StateStoreError { expectsSavedState = true }
            storageBlocked = true
            storageMessage = "Local data could not be read. Your files have been kept untouched. Retry after restoring access, or back them up and start fresh in Settings."
        }
        #if os(macOS)
        loadSourceConnection()
        #endif
    }

    // Source errors are independent of study storage. Restoring a connection after
    // launch never reads/applies a plan until the user requests a refresh preview.
    private func loadSourceConnection() {
        do {
            sourceRecord = try sourceStore.load()
            sourceConfigured = sourceRecord != nil
            sourceMessage = nil
        } catch {
            sourceRecord = nil
            sourceConfigured = true
            sourceMessage = (error as? LocalSourceError ?? .invalidConfiguration).localizedDescription
        }
    }

    func previewSourceConnection(to url: URL) {
        sourcePreview = nil
        do {
            let (connection, plan) = try sourceAdapter.connect(to: url)
            sourcePreview = LocalPlanPreview(previousPlan: state.plan, plan: plan, connection: connection, isNewConnection: true, selectedURL: url)
            sourceMessage = nil
        } catch { sourceFailed(error) }
    }

    func previewSourceRefresh() {
        sourcePreview = nil
        // Retry loading config too, so restoring config access needs no restart.
        loadSourceConnection()
        guard let sourceRecord else { return }
        do {
            let plan = try sourceAdapter.refresh(sourceRecord)
            sourcePreview = LocalPlanPreview(previousPlan: state.plan, plan: plan, connection: sourceRecord, isNewConnection: false)
            sourceMessage = nil
        } catch { sourceFailed(error) }
    }

    func cancelSourcePreview(id: UUID? = nil) {
        if id == nil || sourcePreview?.id == id { sourcePreview = nil }
    }

    @discardableResult
    func applySourcePreview(id: UUID) -> Bool {
        guard let preview = sourcePreview, preview.id == id else { return false }
        guard state.plan == preview.previousPlan else {
            sourcePreview = nil
            sourceMessage = "Your current plan changed while reviewing. Preview the source again before applying."
            return false
        }
        guard !storageBlocked else { return blockedWrite() }
        do {
            return try sourceAdapter.withValidatedConnection(preview.connection, selectedURL: preview.selectedURL) {
                if preview.isNewConnection {
                    try sourceStore.replace(with: preview.connection)
                    sourceRecord = preview.connection
                    sourceConfigured = true
                }
                let saved = mutate {
                    $0.plan = preview.plan
                    if !preview.plan.weeks.contains($0.selectedWeek) { $0.selectedWeek = preview.plan.weeks.first ?? 1 }
                    $0.completedTaskIDs.formIntersection(Set(preview.plan.tasks.map(\.id)))
                }
                guard saved else {
                    // Config and study state are separate atomic files, not a transaction.
                    sourceMessage = "The connection is saved, but your current plan was kept. Recover local study storage, then preview refresh again."
                    return false
                }
                sourcePreview = nil
                sourceMessage = nil
                notice = "Reviewed plan applied. Your source stays untouched."
                return true
            }
        } catch { sourceFailed(error); return false }
    }

    func disconnectSource() {
        do {
            try sourceStore.disconnect()
            sourceRecord = nil
            sourcePreview = nil
            sourceConfigured = false
            sourceMessage = nil
            notice = "Source disconnected. Your imported plan and study history are kept."
        } catch { sourceFailed(error) }
    }

    private func sourceFailed(_ error: Error) {
        sourceMessage = LocalSourceAccess.sanitized(error).localizedDescription
        notice = nil
    }

    var summary: ProgressSummary { ProgressSummary(state: state, now: now(), calendar: calendar) }
    var weekTasks: [PlanTask] { state.plan.tasks.filter { $0.week == state.selectedWeek } }
    var nextTask: PlanTask? { weekTasks.first { !isCompleted($0) } }
    // The source format has no boss field; the week's final task is its closing milestone.
    var weeklyBoss: PlanTask? { weekTasks.last }
    var focusWasLogged: Bool { state.checkIns.contains { $0.id == focus.id } }
    var focusSelectionLocked: Bool { focus.hasStarted }
    var history: [CheckIn] { state.checkIns.sorted { $0.date > $1.date } }
    var currentDate: Date { now() }
    var activityLogs: [CheckIn] { activityLogs(at: now()) }
    var recentDays: [StudyDay] {
        let date = now()
        guard date.timeIntervalSinceReferenceDate.isFinite,
              var interval = calendar.dateInterval(of: .day, for: date) else { return [] }
        let logs = activityLogs(at: date)
        var days: [StudyDay] = []
        for _ in 0..<7 {
            let minutes = logs.filter { $0.date >= interval.start && $0.date < interval.end }
                .reduce(0) { total, log in
                    let sum = total.addingReportingOverflow(log.minutes)
                    return sum.overflow ? Int.max : sum.partialValue
                }
            days.append(StudyDay(date: interval.start, minutes: minutes))
            // Find the actual preceding calendar day, then use its normalized
            // boundaries. Adding a day to a skipped midnight can overlap today.
            guard let previous = calendar.dateInterval(of: .day, for: interval.start.addingTimeInterval(-1)),
                  previous.start < interval.start else { break }
            interval = previous
        }
        return Array(days.reversed())
    }

    private func activityLogs(at date: Date) -> [CheckIn] {
        guard date.timeIntervalSinceReferenceDate.isFinite else { return [] }
        var seen = Set<UUID>()
        return state.checkIns.filter {
            (1...1440).contains($0.minutes) && $0.date.timeIntervalSinceReferenceDate.isFinite &&
                $0.date <= date && calendar.dateInterval(of: .day, for: $0.date) != nil && seen.insert($0.id).inserted
        }
    }

    func isCompleted(_ task: PlanTask) -> Bool {
        task.sourceCompleted || state.completedTaskIDs.contains(task.id)
    }

    func selectWeek(_ week: Int) {
        guard state.plan.weeks.contains(week) else { return }
        mutate { $0.selectedWeek = week }
    }
    func setWeeklyGoal(_ minutes: Int) { mutate { $0.weeklyGoalMinutes = min(2400, max(30, minutes)) } }

    func toggleTask(_ task: PlanTask) {
        guard !task.sourceCompleted, state.plan.tasks.contains(where: { $0.id == task.id && !$0.sourceCompleted }) else { return }
        mutate {
            if $0.completedTaskIDs.contains(task.id) { $0.completedTaskIDs.remove(task.id) }
            else { $0.completedTaskIDs.insert(task.id) }
        }
    }

    @discardableResult
    func logStudy(track: Track, taskID: String?, minutes: Int, note: String) -> Bool {
        guard (1...480).contains(minutes) else {
            report("Choose a study duration", "Enter between 1 and 480 minutes.")
            return false
        }
        let checkIn = CheckIn(taskID: taskID, track: track, date: now(), minutes: minutes, note: String(note.prefix(2000)))
        let saved = mutate { state in
            state.checkIns.append(checkIn)
            creditPlayRecovery(for: checkIn, in: &state)
        }
        if saved { notice = "Study logged. Every focused minute counts." }
        return saved
    }

    func configureFocus(duration: Int? = nil, track: Track? = nil, taskID: String? = nil, replaceTask: Bool = false) {
        guard !focus.hasStarted else { return }
        var next = focus
        if let duration {
            guard FocusRecord.durations.contains(duration) else { return }
            next.duration = duration
            next.session = FocusSession(durationMinutes: duration)
        }
        if let track { next.track = track; next.taskID = nil }
        if replaceTask { next.taskID = taskID }
        saveFocus(next)
    }

    func focusOn(_ task: PlanTask) {
        guard !focus.hasStarted else {
            report("A session is already set", "Finish and log this session, or reset it, before changing its task.")
            return
        }
        var next = focus
        next.track = task.track
        next.taskID = task.id
        if saveFocus(next) { page = .today; notice = "Focus is set to your next step." }
    }

    func toggleFocus() {
        guard !focusWasLogged, !focus.session.isFinished(at: now()) else { return }
        var next = focus
        let date = now()
        if next.session.isRunning {
            closeProductiveInterval(&next, at: date)
            next.session.pause(at: date)
        } else {
            if next.productiveIntervals == nil { next.productiveIntervals = [] }
            next.session.start(at: date)
            guard let deadline = next.session.scheduledEndDate else {
                report("Focus could not start", "Check the device clock and try again.")
                return
            }
            next.hasStarted = true
            // A backward clock adjustment must neither overlap prior recorded
            // work nor turn a normal resume into a storage-corruption error.
            let start = max(date, next.productiveIntervals?.last?.end ?? date)
            next.productiveStartedAt = deadline > start ? start : nil
            next.productiveDeadline = deadline > start ? deadline : nil
        }
        saveFocus(next)
    }

    func resetFocus() {
        var next = FocusRecord()
        next.duration = focus.duration
        next.session = FocusSession(durationMinutes: focus.duration)
        next.track = focus.track
        next.taskID = focus.taskID
        saveFocus(next)
    }

    func logFinishedFocus() {
        guard focus.hasStarted, focus.session.isFinished(at: now()), !focusWasLogged else { return }
        var ended = focus
        closeProductiveInterval(&ended, at: now())
        ended.session.pause(at: now())
        guard saveFocus(ended) else { return }
        let checkIn = CheckIn(id: focus.id, taskID: focus.taskID, track: focus.track, date: ended.productiveIntervals?.last?.end ?? now(), minutes: focus.duration, note: "Focus session")
        if mutate({ state in
            state.checkIns.append(checkIn)
            if var balance = state.playBalance {
                for interval in ended.productiveIntervals ?? [] {
                    _ = try? balance.creditWork(from: interval.start, to: interval.end, now: now())
                }
                state.playBalance = balance
            }
        }) { notice = "Session logged. Take a breath; you earned a break." }
    }

    func importPlan(_ plan: StudyPlan) -> Bool {
        guard !plan.tasks.isEmpty else {
            report("No tasks to import", "Use a ### W1 heading and a tagged checkbox, such as - [ ] #security Explore a threat model.")
            return false
        }
        let saved = mutate {
            $0.plan = plan
            $0.selectedWeek = plan.weeks.first ?? 1
            $0.completedTaskIDs.formIntersection(Set(plan.tasks.map(\.id)))
        }
        if saved { sourcePreview = nil; notice = "Plan imported. The source stays untouched." }
        return saved
    }

    func exportData() -> Data? {
        guard !storageBlocked else {
            report("Recover local data first", "Export is paused because the displayed starter plan may not represent your saved data. Back up and recover the original files in Settings.")
            return nil
        }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            return try encoder.encode(state)
        } catch { report("Export could not be prepared", "Try again. \(error.localizedDescription)"); return nil }
    }

    var opportunities: [CareerOpportunity] { state.opportunities ?? [] }
    var opportunityActions: [CareerOpportunity] {
        OpportunityPipeline.nextActions(opportunities, at: now(), calendar: calendar)
    }

    @discardableResult
    func saveOpportunity(_ record: CareerOpportunity, replacing baseline: CareerOpportunity?) -> Bool {
        notice = nil
        guard opportunityWriteAllowed() else { return false }
        do {
            try record.validate()
            let current = opportunities.first { $0.id == record.id }
            // All windows share this MainActor model. Compare the complete opening
            // record, without a clock/revision timestamp or a suspension before save.
            guard baseline?.id == record.id || baseline == nil, current == baseline else {
                throw OpportunityError.invalid("This opportunity changed or was removed while you were editing. Your draft has not been saved. Copy any changes you want to keep, then return and reopen the current opportunity.")
            }
            var records = opportunities
            if baseline == nil { records.append(record) }
            else if let index = records.firstIndex(where: { $0.id == record.id }) { records[index] = record }
            try OpportunityPipeline.validate(records)
            let saved = mutate { $0.opportunities = records }
            if saved { notice = baseline == nil ? "Opportunity saved." : "Opportunity updated." }
            return saved
        } catch {
            report("Opportunity was not saved", error.localizedDescription)
            return false
        }
    }

    @discardableResult
    func setOpportunityStage(id: UUID, stage: OpportunityStage) -> Bool {
        guard let baseline = opportunities.first(where: { $0.id == id }) else {
            report("Opportunity is unavailable", "Return to your opportunities and choose a current record.")
            return false
        }
        var record = baseline
        record.stage = stage
        return saveOpportunity(record, replacing: baseline)
    }

    /// UI calls this only after explicit confirmation; closing retains the record instead.
    @discardableResult
    func deleteOpportunity(reviewed baseline: CareerOpportunity) -> Bool {
        notice = nil
        guard opportunityWriteAllowed() else { return false }
        guard opportunities.first(where: { $0.id == baseline.id }) == baseline else {
            report("Opportunity was not deleted", "This opportunity changed or was removed after you opened the confirmation. Review its current details, then choose Delete opportunity again if you still want to remove it.")
            return false
        }
        let saved = mutate { $0.opportunities?.removeAll { $0.id == baseline.id } }
        if saved { notice = "Opportunity deleted." }
        return saved
    }

    private func opportunityWriteAllowed() -> Bool {
        guard !storageBlocked else { return blockedWrite() }
        guard !expectsSavedState || FileManager.default.fileExists(atPath: storeURL.path) else {
            storageBlocked = true
            storageMessage = KnownStateError.missing.localizedDescription
            report("Saved data is missing", storageMessage)
            return false
        }
        return true
    }

    var canRestoreBackup: Bool { !storageBlocked && !focus.hasStarted }

    func prepareRestore(fileURL: URL) {
        notice = nil
        restoreDraft = nil
        guard restoreAllowed() else { return }
        let scoped = fileURL.startAccessingSecurityScopedResource()
        defer { if scoped { fileURL.stopAccessingSecurityScopedResource() } }
        do {
            let preview = try restoreEngine.preview(fileURL: fileURL)
            if preview.current != nil { expectsSavedState = true }
            sourcePreview = nil
            restoreDraft = RestoreDraft(preview: preview)
        } catch { restoreFailed(error) }
    }

    func cancelRestorePreview(id: UUID? = nil) {
        if id == nil || restoreDraft?.id == id { restoreDraft = nil }
    }

    @discardableResult
    func confirmRestore(id: UUID) -> Bool {
        notice = nil
        guard let draft = restoreDraft, draft.id == id else {
            report("Review a backup first", "This review is no longer current. Choose the backup again before restoring.")
            return false
        }
        guard restoreAllowed() else { restoreDraft = nil; return false }
        do {
            // All state writers use this actor; no suspension between the guards and apply.
            let receipt = try restoreEngine.apply(draft.preview, at: now())
            state = receipt.state
            expectsSavedState = true
            restoreDraft = nil
            sourcePreview = nil
            issue = nil
            notice = receipt.rollbackFileName.map { "Backup restored. Your previous study data is kept in \($0)." }
                ?? "Backup restored. Your plan and study history are ready."
            return true
        } catch {
            restoreDraft = nil
            restoreFailed(error)
            return false
        }
    }

    private func restoreAllowed() -> Bool {
        guard !storageBlocked else { _ = blockedWrite(); return false }
        guard !expectsSavedState || FileManager.default.fileExists(atPath: storeURL.path) else {
            storageBlocked = true
            storageMessage = KnownStateError.missing.localizedDescription
            report("Saved data is missing", storageMessage)
            return false
        }
        guard !focus.hasStarted else {
            report("Finish your focus session first", "Log completed focus and choose New session, or discard the current session before restoring. Your timer has not changed.")
            return false
        }
        return true
    }

    private func restoreFailed(_ error: Error) {
        notice = nil
        let failure = error as? BackupRestoreError
        switch failure {
        case .existingStateUnavailable, .replacementFailed, .replacementUnverified:
            expectsSavedState = true
            storageBlocked = true
            storageMessage = failure?.localizedDescription ?? "Retry loading local data before making changes."
        default: break
        }
        report("Backup was not restored", failure?.localizedDescription ?? "The selected backup could not be restored. Your existing backups are kept.")
    }

    func resetProgress() {
        guard !storageBlocked else { _ = blockedWrite(); return }
        var fresh = state
        fresh.completedTaskIDs = []
        fresh.checkIns = []
        let freshFocus = FocusRecord()
        do {
            // Validate both originals before either write. Keep the timer untouched
            // until the state write succeeds; publish memory only after both writes.
            _ = try store.load()
            let oldStateBytes = FileManager.default.fileExists(atPath: storeURL.path) ? try Data(contentsOf: storeURL) : nil
            if FileManager.default.fileExists(atPath: focusURL.path) {
                try validateFocus(JSONDecoder().decode(FocusRecord.self, from: Data(contentsOf: focusURL)))
            }
            try store.save(fresh)
            do {
                try writeFocus(freshFocus)
            } catch {
                // Atomic focus writes preserve the old timer on failure. Restore
                // state too, so an unsuccessful reset never discards study history.
                if let oldStateBytes {
                    do { try oldStateBytes.write(to: storeURL, options: .atomic) }
                    catch {
                        // If storage cannot roll back, retain a recoverable copy.
                        let backup = storeURL.appendingPathExtension("\(UUID().uuidString).reset.backup")
                        try oldStateBytes.write(to: backup, options: .atomic)
                        throw ResetError.restoreBackup
                    }
                } else {
                    try FileManager.default.removeItem(at: storeURL)
                }
                throw error
            }
            state = fresh
            expectsSavedState = true
            focus = freshFocus
            notice = "Local study history reset. Your plan is ready for a fresh start."
        } catch {
            storageBlocked = true
            storageMessage = "Progress reset could not finish. Your timer has been preserved and changes are paused. Restore storage access, then retry loading."
            report("Progress was not reset", "The active timer is unchanged. Check available space and file permissions before retrying. \(error.localizedDescription)")
        }
    }

    func retryStorage() {
        notice = nil
        do {
            let saved = try store.load()
            if saved == nil, expectsSavedState { throw KnownStateError.missing }
            let loaded = saved ?? AppState(plan: .sample)
            var loadedFocus = FocusRecord()
            if FileManager.default.fileExists(atPath: focusURL.path) {
                loadedFocus = try JSONDecoder().decode(FocusRecord.self, from: Data(contentsOf: focusURL))
                try validateFocus(loadedFocus)
            }
            state = loaded
            expectsSavedState = saved != nil
            focus = loadedFocus
            storageBlocked = false
            storageMessage = ""
            notice = "Local data loaded successfully."
        } catch {
            storageBlocked = true
            storageMessage = "Restore file access or use explicit backup and recovery. \(error.localizedDescription)"
            report("Local data is still unavailable", storageMessage)
        }
    }

    /// Explicit recovery copies every existing local file before any removal.
    /// The separate source connection and imported Markdown cannot be touched here.
    func backupAndRecover() {
        let manager = FileManager.default
        let fresh = AppState(plan: .sample)
        let freshFocus = FocusRecord()
        var backups: [(original: URL, backup: URL)] = []
        do {
            for original in [storeURL, focusURL] where manager.fileExists(atPath: original.path) {
                let backup = original.appendingPathExtension("\(UUID().uuidString).backup")
                try manager.copyItem(at: original, to: backup)
                backups.append((original, backup))
            }
            for item in backups { try manager.removeItem(at: item.original) }
            try store.save(fresh)
            try writeFocus(freshFocus)
            state = fresh
            expectsSavedState = true
            focus = freshFocus
            storageBlocked = false
            storageMessage = ""
            notice = "Fresh local data created. Original files are preserved as .backup copies beside app storage."
        } catch {
            for item in backups {
                if manager.fileExists(atPath: item.original.path) { try? manager.removeItem(at: item.original) }
                try? manager.copyItem(at: item.backup, to: item.original)
            }
            storageBlocked = true
            report("Recovery could not finish", "Backup copies have been preserved. Check storage space and file permissions, then retry. \(error.localizedDescription)")
        }
    }

    var playSnapshot: PlayBalance { (state.playBalance ?? PlayBalance()).snapshot(at: now()) }
    var canChangePlayAllowance: Bool {
        (state.playBalance ?? PlayBalance()).mayChangeAllowance(at: now(), calendar: calendar)
    }

    func togglePlay() {
        let date = now()
        changePlayBalance { balance in
            if balance.isPlaying { try balance.pause(at: date) }
            else { try balance.start(at: date) }
        }
    }

    func changePlayAllowance(_ minutes: Int) {
        let date = now()
        changePlayBalance { try $0.changeAllowance(to: minutes, at: date, calendar: calendar) }
    }

    private func changePlayBalance(_ change: (inout PlayBalance) throws -> Void) {
        guard !storageBlocked else { _ = blockedWrite(); return }
        var next = state
        var balance = next.playBalance ?? PlayBalance()
        do {
            try change(&balance)
            try balance.validate()
            next.playBalance = balance
            if save(next) { notice = balance.isLocked ? "Your next window is earned with 3 productive hours." : "Play balance saved." }
        } catch { report("Play balance could not change", error.localizedDescription) }
    }

    private func creditPlayRecovery(for entry: CheckIn, in state: inout AppState) {
        guard var balance = state.playBalance, (1...1440).contains(entry.minutes) else { return }
        // Logs describe an estimated work interval ending at their saved timestamp.
        // The domain clips pre-lock time and unions overlaps; work cannot be prebanked.
        let start = entry.date.addingTimeInterval(-Double(entry.minutes) * 60)
        do {
            try balance.creditWork(from: start, to: entry.date, now: now())
            state.playBalance = balance
        } catch { /* StateStore still validates the proposed log before any save. */ }
    }

    func report(_ title: String, _ message: String) {
        notice = nil
        issue = AppIssue(title: title, message: message)
    }

    @discardableResult private func mutate(_ change: (inout AppState) -> Void) -> Bool {
        guard !storageBlocked else { return blockedWrite() }
        var next = state
        change(&next)
        return save(next)
    }

    @discardableResult private func save(_ next: AppState) -> Bool {
        guard !storageBlocked else { return blockedWrite() }
        do { try store.save(next); state = next; expectsSavedState = true; return true }
        catch {
            storageBlocked = true
            storageMessage = "Local data could not be saved. Changes are paused to protect your files. Restore storage space or access, then retry loading in Settings."
            report("Your change was not saved", "The previous state is still shown. Check storage space and file access, then try again. \(error.localizedDescription)")
            return false
        }
    }

    @discardableResult private func saveFocus(_ next: FocusRecord) -> Bool {
        guard !storageBlocked else { return blockedWrite() }
        do { try writeFocus(next); focus = next; return true }
        catch {
            storageBlocked = true
            storageMessage = "The saved timer could not be updated. Changes are paused to protect your files. Retry loading or explicitly back up and recover in Settings."
            report("Timer change was not saved", "The timer is unchanged. Check storage space and file access, then try again. \(error.localizedDescription)")
            return false
        }
    }

    private func writeFocus(_ record: FocusRecord) throws {
        _ = try store.load()
        if FileManager.default.fileExists(atPath: focusURL.path) {
            try validateFocus(JSONDecoder().decode(FocusRecord.self, from: Data(contentsOf: focusURL)))
        }
        try validateFocus(record)
        try FileManager.default.createDirectory(at: focusURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(record).write(to: focusURL, options: .atomic)
    }

    private func validateFocus(_ record: FocusRecord) throws {
        var reset = record.session
        reset.reset()
        guard FocusRecord.durations.contains(record.duration),
              reset.remainingSeconds(at: now()) == record.duration * 60,
              record.hasStarted || !record.session.isRunning else { throw CocoaError(.fileReadCorruptFile) }
        var previousEnd: Date?
        var seconds: TimeInterval = 0
        for interval in record.productiveIntervals ?? [] {
            guard interval.start.timeIntervalSinceReferenceDate.isFinite, interval.end.timeIntervalSinceReferenceDate.isFinite,
                  interval.end > interval.start, previousEnd.map({ interval.start >= $0 }) ?? true else { throw CocoaError(.fileReadCorruptFile) }
            seconds += interval.end.timeIntervalSince(interval.start)
            previousEnd = interval.end
        }
        if let start = record.productiveStartedAt, let deadline = record.productiveDeadline {
            guard start.timeIntervalSinceReferenceDate.isFinite, deadline.timeIntervalSinceReferenceDate.isFinite,
                  deadline > start, record.session.isRunning,
                  deadline == record.session.scheduledEndDate,
                  previousEnd.map({ start >= $0 }) ?? true else { throw CocoaError(.fileReadCorruptFile) }
            seconds += deadline.timeIntervalSince(start)
        } else if record.productiveStartedAt != nil || record.productiveDeadline != nil { throw CocoaError(.fileReadCorruptFile) }
        guard seconds.isFinite, seconds <= Double(record.duration * 60) + 0.001 else { throw CocoaError(.fileReadCorruptFile) }
    }

    private func closeProductiveInterval(_ record: inout FocusRecord, at date: Date) {
        if let start = record.productiveStartedAt, let deadline = record.productiveDeadline {
            let end = min(date, deadline)
            if end > start {
                if record.productiveIntervals == nil { record.productiveIntervals = [] }
                record.productiveIntervals?.append(WorkInterval(start: start, end: end))
            }
        }
        record.productiveStartedAt = nil
        record.productiveDeadline = nil
    }

    private func blockedWrite() -> Bool {
        report("Local data needs attention", "Changes are paused to protect unreadable data. Open Settings to retry loading or explicitly back up and recover.")
        return false
    }
}
