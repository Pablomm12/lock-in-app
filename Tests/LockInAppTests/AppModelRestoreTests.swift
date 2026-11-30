import Foundation
import Testing
@testable import LockInCore
@testable import LockInApp

@MainActor
struct AppModelRestoreTests {
    private func backup(_ state: AppState, in fixture: ModelTestFixture) throws -> URL {
        let url = fixture.directory.appendingPathComponent("chosen-backup.json")
        try JSONEncoder().encode(state).write(to: url)
        return url
    }

    @Test func firstLaunchCanRestoreWithoutCreatingAnUnnecessaryRollback() throws {
        try withModelFixture { f in
            let model = f.makeModel()
            var incoming = f.syntheticState()
            incoming.completedTaskIDs = ["local-task"]
            model.prepareRestore(fileURL: try backup(incoming, in: f))
            #expect(model.restoreDraft?.preview.current == nil)
            #expect(model.confirmRestore(id: try #require(model.restoreDraft?.id)))
            #expect(try f.savedState() == incoming)
            #expect(f.makeModel().state == incoming)
            #expect(try FileManager.default.contentsOfDirectory(atPath: f.directory.path).allSatisfy { !$0.contains(".restore-") })
        }
    }

    @Test(arguments: [false, true])
    func missingKnownDataCannotDropPlayOrWeeklyLimits(seeded: Bool) throws {
        try withModelFixture { f in
            if seeded { try f.seed() }
            let model = f.makeModel()
            model.changePlayAllowance(240)
            model.togglePlay()
            f.clock.advance(4 * 60 * 60)
            model.togglePlay()
            let state = model.state
            #expect(state.playBalance?.isLocked == true)
            #expect(!model.canChangePlayAllowance)
            try FileManager.default.removeItem(at: f.stateURL)
            model.prepareRestore(fileURL: try backup(AppState(plan: .sample), in: f))
            #expect(model.restoreDraft == nil)
            #expect(model.storageBlocked)
            #expect(model.state == state)
            model.retryStorage()
            #expect(model.storageBlocked)
            #expect(model.state == state)
            #expect(model.notice == nil)
            #expect(!model.canChangePlayAllowance)
        }
    }

    @Test func disappearedUnverifiedReplacementCannotBecomeAFirstLaunchOnRetry() throws {
        try withModelFixture { f in
            var state = f.syntheticState()
            var play = PlayBalance()
            try play.changeAllowance(to: 240, at: f.clock.date, calendar: f.calendar)
            try play.start(at: f.clock.date.addingTimeInterval(-4 * 60 * 60))
            try play.pause(at: f.clock.date)
            state.playBalance = play
            try f.seed(state)
            let engine = BackupRestore(storeURL: f.stateURL, files: DisappearingRestoreWrite())
            let model = AppModel(url: f.stateURL, now: { f.clock.date }, calendar: f.calendar, restoreEngine: engine)
            model.prepareRestore(fileURL: try backup(AppState(plan: .sample), in: f))
            #expect(!model.confirmRestore(id: try #require(model.restoreDraft?.id)))
            #expect(model.storageBlocked)
            model.retryStorage()
            #expect(model.storageBlocked)
            #expect(model.state == state)
            #expect(model.notice == nil)
            #expect(!model.canChangePlayAllowance)
        }
    }

    @Test func blockedInitialStorageRequiresSeparateRecoveryBeforeRestore() throws {
        try withModelFixture { f in
            let future = Data("{\"schemaVersion\":999}".utf8)
            try future.write(to: f.stateURL)
            let model = f.makeModel()
            model.prepareRestore(fileURL: try backup(AppState(plan: .sample), in: f))
            #expect(model.storageBlocked)
            #expect(model.restoreDraft == nil)
            #expect(try Data(contentsOf: f.stateURL) == future)
        }
    }

    @Test func previewAndCancelLeaveEveryLocalFileUnchanged() throws {
        try withModelFixture { f in
            try f.seed()
            let model = f.makeModel()
            model.configureFocus(duration: 45)
            let sourceURL = f.directory.appendingPathComponent("state.source.json")
            let metadata = Data("private synthetic source metadata".utf8)
            try metadata.write(to: sourceURL)
            let before = try Data(contentsOf: f.stateURL)
            let focus = try Data(contentsOf: f.focusURL)
            model.prepareRestore(fileURL: try backup(AppState(plan: .sample), in: f))
            let draft = try #require(model.restoreDraft)
            #expect(draft.preview.current?.planTitle == "Synthetic practice")
            #expect(try Data(contentsOf: f.stateURL) == before)
            #expect(try Data(contentsOf: f.focusURL) == focus)
            model.cancelRestorePreview(id: draft.id)
            #expect(model.restoreDraft == nil)
            #expect(try Data(contentsOf: f.stateURL) == before)
            #expect(try Data(contentsOf: sourceURL) == metadata)
            #expect(try FileManager.default.contentsOfDirectory(atPath: f.directory.path).allSatisfy { !$0.contains(".restore-") })
        }
    }

    @Test func successfulRestoreReloadsHistoryWithoutEarningPlayAndKeepsSidecars() throws {
        try withModelFixture { f in
            var current = f.syntheticState()
            var play = PlayBalance()
            try play.start(at: f.clock.date.addingTimeInterval(-21_600))
            try play.pause(at: f.clock.date.addingTimeInterval(-10_800))
            try play.changeAllowance(to: 240, at: f.clock.date, calendar: f.calendar)
            current.playBalance = play
            try f.seed(current)
            let sourceURL = f.directory.appendingPathComponent("state.source.json")
            try LocalSourceStore(url: sourceURL).replace(with: LocalSourceRecord(bookmark: Data([1, 2, 3])))
            let sourceBytes = try Data(contentsOf: sourceURL)
            let model = f.makeModel()
            model.configureFocus(duration: 45)
            let focusBytes = try Data(contentsOf: f.focusURL)
            let original = try Data(contentsOf: f.stateURL)
            var incoming = f.syntheticState()
            incoming.plan.title = "Restored synthetic plan"
            incoming.selectedWeek = 2
            incoming.completedTaskIDs = ["local-task", "older-task"]
            incoming.weeklyGoalMinutes = 480
            // Replaying this as new work would incorrectly earn an entire recovery.
            incoming.checkIns = [CheckIn(track: .career, date: f.clock.date, minutes: 180, note: "Synthetic saved work")]
            let selected = try backup(incoming, in: f)
            model.prepareRestore(fileURL: selected)
            let id = try #require(model.restoreDraft?.id)
            try FileManager.default.removeItem(at: selected)
            #expect(model.confirmRestore(id: id))
            incoming.playBalance = play
            #expect(model.state == incoming)
            #expect(try f.savedState() == incoming)
            #expect(model.state.playBalance?.isLocked == true)
            #expect(model.state.playBalance?.creditedSeconds == 0)
            #expect(try Data(contentsOf: f.focusURL) == focusBytes)
            #expect(try Data(contentsOf: sourceURL) == sourceBytes)
            let rollback = try #require(FileManager.default.contentsOfDirectory(at: f.directory, includingPropertiesForKeys: nil).first { $0.lastPathComponent.contains(".restore-") })
            #expect(try Data(contentsOf: rollback) == original)
            #expect(model.restoreDraft == nil)
            #expect(model.notice != nil)
            let relaunched = f.makeModel()
            #expect(!relaunched.storageBlocked)
            #expect(relaunched.state == incoming)
            #expect(relaunched.focus.duration == 45)
        }
    }

    @Test(arguments: ["running", "paused", "finished", "logged"])
    func everyBegunFocusStateRefusesPreparation(phase: String) throws {
        try withModelFixture { f in
            try f.seed()
            let model = f.makeModel()
            model.toggleFocus()
            if phase == "paused" { model.toggleFocus() }
            if phase == "finished" || phase == "logged" { f.clock.advance(25 * 60) }
            if phase == "logged" { model.logFinishedFocus() }
            let state = try Data(contentsOf: f.stateURL)
            let focus = try Data(contentsOf: f.focusURL)
            model.prepareRestore(fileURL: try backup(AppState(plan: .sample), in: f))
            #expect(model.restoreDraft == nil)
            #expect(!model.canRestoreBackup)
            #expect(!model.storageBlocked)
            #expect(try Data(contentsOf: f.stateURL) == state)
            #expect(try Data(contentsOf: f.focusURL) == focus)
        }
    }

    @Test func focusStartingAfterPreviewIsRecheckedAtConfirmation() throws {
        try withModelFixture { f in
            try f.seed()
            let model = f.makeModel()
            model.prepareRestore(fileURL: try backup(AppState(plan: .sample), in: f))
            let id = try #require(model.restoreDraft?.id)
            model.toggleFocus()
            let state = try Data(contentsOf: f.stateURL)
            let focus = try Data(contentsOf: f.focusURL)
            #expect(!model.confirmRestore(id: id))
            #expect(model.restoreDraft == nil)
            #expect(try Data(contentsOf: f.stateURL) == state)
            #expect(try Data(contentsOf: f.focusURL) == focus)
        }
    }

    @Test func stalePlayPreviewClearsSuccessWithoutReplacingOrBlockingStudy() throws {
        try withModelFixture { f in
            try f.seed()
            let model = f.makeModel()
            model.prepareRestore(fileURL: try backup(AppState(plan: .sample), in: f))
            let id = try #require(model.restoreDraft?.id)
            model.togglePlay()
            let state = try Data(contentsOf: f.stateURL)
            #expect(model.notice != nil)
            #expect(!model.confirmRestore(id: id))
            #expect(model.notice == nil)
            #expect(model.restoreDraft == nil)
            #expect(!model.storageBlocked)
            #expect(try Data(contentsOf: f.stateURL) == state)
            #expect(model.logStudy(track: .go, taskID: nil, minutes: 5, note: "Still usable"))
        }
    }

    @Test func sourceRefreshInvalidatesRestoreAndRestoreClearsSourcePreview() throws {
        try withModelFixture { f in
            try f.seed()
            let source = f.directory.appendingPathComponent("Synthetic.md")
            var markdown = "# Synthetic\n### W1\n- [ ] #go First task"
            try Data(markdown.utf8).write(to: source)
            let access = LocalSourceAccess(
                makeBookmark: { _ in Data([1]) }, resolve: { _ in ResolvedLocalSource(url: source, isStale: false) },
                startAccess: { _ in true }, stopAccess: { _ in }, read: { _ in Data(markdown.utf8) })
            let model = AppModel(url: f.stateURL, now: { f.clock.date }, calendar: f.calendar,
                                 sourceAdapter: LocalPlanSource(access: access))
            model.previewSourceConnection(to: source)
            #expect(model.applySourcePreview(id: try #require(model.sourcePreview?.id)))
            let selected = try backup(AppState(plan: .sample), in: f)
            model.prepareRestore(fileURL: selected)
            let restoreID = try #require(model.restoreDraft?.id)
            markdown += "\n- [ ] #security Second task"
            model.previewSourceRefresh()
            #expect(model.applySourcePreview(id: try #require(model.sourcePreview?.id)))
            #expect(!model.confirmRestore(id: restoreID))
            #expect(model.state.plan.tasks.count == 2)
            model.previewSourceRefresh()
            #expect(model.sourcePreview != nil)
            model.prepareRestore(fileURL: selected)
            #expect(model.sourcePreview == nil)
            #expect(model.restoreDraft != nil)
        }
    }

    @Test func invalidSelectionAndOldSheetCannotReplaceNewReview() throws {
        try withModelFixture { f in
            try f.seed()
            let model = f.makeModel()
            let selected = try backup(AppState(plan: .sample), in: f)
            model.prepareRestore(fileURL: selected)
            let old = try #require(model.restoreDraft?.id)
            model.prepareRestore(fileURL: selected)
            let current = try #require(model.restoreDraft?.id)
            model.cancelRestorePreview(id: old)
            #expect(model.restoreDraft?.id == current)
            #expect(!model.confirmRestore(id: old))
            #expect(model.restoreDraft?.id == current)
            #expect(model.logStudy(track: .go, taskID: nil, minutes: 5, note: "Synthetic"))
            let before = try Data(contentsOf: f.stateURL)
            try Data("not JSON".utf8).write(to: selected)
            model.prepareRestore(fileURL: selected)
            #expect(model.restoreDraft == nil)
            #expect(model.notice == nil)
            #expect(!model.storageBlocked)
            #expect(try Data(contentsOf: f.stateURL) == before)
        }
    }

    @Test func corruptedCurrentStateCannotBeOverwrittenByRestore() throws {
        try withModelFixture { f in
            try f.seed()
            let model = f.makeModel()
            model.prepareRestore(fileURL: try backup(AppState(plan: .sample), in: f))
            let id = try #require(model.restoreDraft?.id)
            let corrupt = Data("broken current state".utf8)
            try corrupt.write(to: f.stateURL)
            #expect(!model.confirmRestore(id: id))
            #expect(model.storageBlocked)
            #expect(try Data(contentsOf: f.stateURL) == corrupt)
            #expect(!model.logStudy(track: .go, taskID: nil, minutes: 5, note: "Blocked"))
        }
    }

    @Test func uncertainReplacementBlocksWritesUntilSuccessfulReload() throws {
        try withModelFixture { f in
            try f.seed()
            let original = try Data(contentsOf: f.stateURL)
            let engine = BackupRestore(storeURL: f.stateURL, files: CorruptingRestoreWrite())
            let model = AppModel(url: f.stateURL, now: { f.clock.date }, calendar: f.calendar, restoreEngine: engine)
            model.prepareRestore(fileURL: try backup(AppState(plan: .sample), in: f))
            #expect(!model.confirmRestore(id: try #require(model.restoreDraft?.id)))
            #expect(model.storageBlocked)
            #expect(model.notice == nil)
            #expect(model.state.plan.title == "Synthetic practice")
            #expect(!model.logStudy(track: .go, taskID: nil, minutes: 5, note: "Blocked"))
            let rollback = try #require(FileManager.default.contentsOfDirectory(at: f.directory, includingPropertiesForKeys: nil).first { $0.lastPathComponent.contains(".restore-") })
            #expect(try Data(contentsOf: rollback) == original)
            try original.write(to: f.stateURL, options: .atomic)
            model.retryStorage()
            #expect(!model.storageBlocked)
            #expect(model.logStudy(track: .go, taskID: nil, minutes: 5, note: "Recovered"))
        }
    }
}

/// Deterministic disk fault: replacement returns, but persisted bytes cannot be verified.
private struct CorruptingRestoreWrite: BackupRestoreFileSystem {
    private let native = LocalBackupRestoreFileSystem()
    func read(_ url: URL, maximumBytes: Int) throws -> Data? { try native.read(url, maximumBytes: maximumBytes) }
    func writeRollback(_ data: Data, to url: URL) throws { try native.writeRollback(data, to: url) }
    func replaceState(_ data: Data, at url: URL) throws { try native.replaceState(Data("{".utf8), at: url) }
}

private struct DisappearingRestoreWrite: BackupRestoreFileSystem {
    private let native = LocalBackupRestoreFileSystem()
    func read(_ url: URL, maximumBytes: Int) throws -> Data? { try native.read(url, maximumBytes: maximumBytes) }
    func writeRollback(_ data: Data, to url: URL) throws { try native.writeRollback(data, to: url) }
    func replaceState(_ data: Data, at url: URL) throws {
        try native.replaceState(data, at: url)
        try FileManager.default.removeItem(at: url)
    }
}
