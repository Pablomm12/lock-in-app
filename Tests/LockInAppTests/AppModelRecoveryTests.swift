import Foundation
import Testing
import LockInCore
@testable import LockInApp

private enum LocalFileFault: CaseIterable, Sendable {
    case corruptState, corruptFocus, bothCorrupt, futureState, focusDurationMismatch, invalidFocusCodable
}

private struct DamagedModelFiles {
    let state: AppState
    let focus: FocusRecord
    let validStateBytes: Data
    let validFocusBytes: Data
    let damagedStateBytes: Data
    let damagedFocusBytes: Data
}

@MainActor
private func damageFiles(_ fault: LocalFileFault, fixture: ModelTestFixture) throws -> DamagedModelFiles {
    let state = fixture.syntheticState()
    try fixture.seed(state)
    var focus = FocusRecord()
    focus.hasStarted = true
    focus.session.start(at: fixture.clock.date)
    try fixture.writeFocus(focus)
    let validState = try Data(contentsOf: fixture.stateURL)
    let validFocus = try Data(contentsOf: fixture.focusURL)
    switch fault {
    case .corruptState:
        try Data("synthetic corrupt state".utf8).write(to: fixture.stateURL)
    case .corruptFocus:
        try Data("synthetic corrupt timer".utf8).write(to: fixture.focusURL)
    case .bothCorrupt:
        try Data("synthetic corrupt state".utf8).write(to: fixture.stateURL)
        try Data("synthetic corrupt timer".utf8).write(to: fixture.focusURL)
    case .futureState:
        try Data("{\"schemaVersion\":999,\"syntheticFutureData\":true}".utf8).write(to: fixture.stateURL)
    case .focusDurationMismatch:
        var mismatched = focus
        mismatched.duration = 15 // The independently Codable session still contains 25 minutes.
        try fixture.writeFocus(mismatched)
    case .invalidFocusCodable:
        var invalid = try #require(JSONSerialization.jsonObject(with: validFocus) as? [String: Any])
        var session = try #require(invalid["session"] as? [String: Any])
        session["durationMinutes"] = -1
        invalid["session"] = session
        try JSONSerialization.data(withJSONObject: invalid).write(to: fixture.focusURL)
    }
    return DamagedModelFiles(
        state: state, focus: focus, validStateBytes: validState, validFocusBytes: validFocus,
        damagedStateBytes: try Data(contentsOf: fixture.stateURL),
        damagedFocusBytes: try Data(contentsOf: fixture.focusURL)
    )
}

@Suite @MainActor
struct AppModelRecoveryTests {
    @Test(arguments: LocalFileFault.allCases)
    private func damagedFilesBlockAllWritesAndExportWithoutReplacingBytes(fault: LocalFileFault) throws {
        try withModelFixture { fixture in
            let files = try damageFiles(fault, fixture: fixture)
            let model = fixture.makeModel()
            #expect(model.storageBlocked)
            #expect(!model.storageMessage.isEmpty)
            let shownState = model.state
            let shownFocus = model.focus
            let task = try #require(model.state.plan.tasks.first)
            model.toggleTask(task)
            model.selectWeek(2)
            model.setWeeklyGoal(300)
            #expect(!model.logStudy(track: .go, taskID: nil, minutes: 20, note: "Synthetic blocked log"))
            #expect(!model.importPlan(fixture.syntheticState().plan))
            model.configureFocus(duration: 45, track: .security)
            model.focusOn(task)
            model.toggleFocus()
            model.resetFocus()
            model.logFinishedFocus()
            model.resetProgress()
            let exported = model.exportData()
            #expect(exported == nil)
            #expect(model.issue != nil)
            #expect(model.notice == nil)
            #expect(model.state == shownState)
            #expect(model.focus == shownFocus)
            #expect(try Data(contentsOf: fixture.stateURL) == files.damagedStateBytes)
            #expect(try Data(contentsOf: fixture.focusURL) == files.damagedFocusBytes)
        }
    }

    @Test(arguments: LocalFileFault.allCases)
    private func retryStaysBlockedUntilBothFilesAreValidThenLoadsWithoutWriting(fault: LocalFileFault) throws {
        try withModelFixture { fixture in
            let files = try damageFiles(fault, fixture: fixture)
            let model = fixture.makeModel()
            model.retryStorage()
            #expect(model.storageBlocked)
            #expect(model.issue != nil)
            #expect(model.notice == nil)
            #expect(try Data(contentsOf: fixture.stateURL) == files.damagedStateBytes)
            #expect(try Data(contentsOf: fixture.focusURL) == files.damagedFocusBytes)

            try files.validStateBytes.write(to: fixture.stateURL, options: .atomic)
            try files.validFocusBytes.write(to: fixture.focusURL, options: .atomic)
            model.issue = nil // The user dismissed the failed retry alert before trying again.
            model.retryStorage()
            #expect(!model.storageBlocked)
            #expect(model.storageMessage.isEmpty)
            #expect(model.state == files.state)
            #expect(model.focus == files.focus)
            #expect(try Data(contentsOf: fixture.stateURL) == files.validStateBytes)
            #expect(try Data(contentsOf: fixture.focusURL) == files.validFocusBytes)
            #expect(model.logStudy(track: .career, taskID: nil, minutes: 5, note: "Synthetic after repair"))
            #expect(try fixture.savedState() == model.state)
        }
    }

    @Test(arguments: LocalFileFault.allCases)
    private func explicitRecoveryBacksUpExactOriginalBytesAndKeepsOlderBackups(fault: LocalFileFault) throws {
        try withModelFixture { fixture in
            let files = try damageFiles(fault, fixture: fixture)
            let previousBackup = fixture.directory.appendingPathComponent("older.backup")
            let previousBytes = Data("synthetic earlier backup".utf8)
            try previousBytes.write(to: previousBackup)
            let model = fixture.makeModel()
            model.backupAndRecover()
            #expect(!model.storageBlocked)
            #expect(model.storageMessage.isEmpty)
            #expect(model.state == AppState(plan: .sample))
            #expect(!model.focus.hasStarted)
            #expect(model.focus.id != files.focus.id)
            #expect(model.focus.duration == 25)
            #expect(try fixture.savedState() == model.state)
            #expect(fixture.makeModel().state == model.state)
            #expect(fixture.makeModel().focus == model.focus)
            let siblings = try FileManager.default.contentsOfDirectory(at: fixture.directory, includingPropertiesForKeys: nil)
            let backups = siblings.filter {
                $0.pathExtension == "backup" && $0.lastPathComponent != previousBackup.lastPathComponent
            }
            #expect(backups.count == 2)
            let stateBackup = try #require(backups.first { $0.lastPathComponent.hasPrefix("state.json.") })
            let focusBackup = try #require(backups.first { $0.lastPathComponent.hasPrefix("state.focus.json.") })
            #expect(try Data(contentsOf: stateBackup) == files.damagedStateBytes)
            #expect(try Data(contentsOf: focusBackup) == files.damagedFocusBytes)
            #expect(try Data(contentsOf: previousBackup) == previousBytes)
            #expect(model.logStudy(track: .security, taskID: nil, minutes: 8, note: "Synthetic after recovery"))
        }
    }

    @Test func failedStateSaveLeavesMemoryAndBytesUnchangedAndClearsSuccessNotice() throws {
        try withModelFixture { fixture in
            try fixture.seed()
            let model = fixture.makeModel()
            #expect(model.logStudy(track: .go, taskID: nil, minutes: 10, note: "Synthetic first save"))
            #expect(model.notice != nil)
            let before = model.state
            let corrupt = Data("synthetic concurrent corruption".utf8)
            try corrupt.write(to: fixture.stateURL)
            #expect(!model.logStudy(track: .go, taskID: nil, minutes: 20, note: "Synthetic failed save"))
            #expect(model.storageBlocked)
            #expect(model.issue != nil)
            #expect(model.state == before)
            #expect(model.notice == nil)
            #expect(try Data(contentsOf: fixture.stateURL) == corrupt)
        }
    }

    @Test func failedTimerSaveLeavesTimerAndBytesUnchangedAndClearsSuccessNotice() throws {
        try withModelFixture { fixture in
            try fixture.seed()
            let model = fixture.makeModel()
            model.focusOn(try #require(model.state.plan.tasks.first))
            #expect(model.notice != nil)
            let before = model.focus
            let stateBytes = try Data(contentsOf: fixture.stateURL)
            let corrupt = Data("synthetic concurrent timer corruption".utf8)
            try corrupt.write(to: fixture.focusURL)
            model.toggleFocus()
            #expect(model.storageBlocked)
            #expect(model.issue != nil)
            #expect(model.focus == before)
            #expect(model.notice == nil)
            #expect(try Data(contentsOf: fixture.stateURL) == stateBytes)
            #expect(try Data(contentsOf: fixture.focusURL) == corrupt)
        }
    }

    @Test func failedProgressResetDoesNotDiscardThePersistedActiveTimer() throws {
        try withModelFixture { fixture in
            var initial = fixture.syntheticState()
            initial.completedTaskIDs = ["local-task"]
            initial.checkIns = [CheckIn(track: .go, date: fixture.clock.date, minutes: 10)]
            try fixture.seed(initial)
            let model = fixture.makeModel()
            model.configureFocus(duration: 15, track: .go, taskID: "local-task", replaceTask: true)
            model.toggleFocus()
            fixture.clock.advance(60)
            let before = model.focus
            let focusBytes = try Data(contentsOf: fixture.focusURL)
            let corrupt = Data("synthetic concurrent corruption".utf8)
            try corrupt.write(to: fixture.stateURL)
            model.resetProgress()
            #expect(model.storageBlocked)
            #expect(model.state == initial)
            #expect(model.focus == before)
            #expect(try Data(contentsOf: fixture.focusURL) == focusBytes)
            #expect(try Data(contentsOf: fixture.stateURL) == corrupt)
        }
    }

    @Test func failedFocusLogCanBeRetriedWithTheSameUUIDAfterRepair() throws {
        try withModelFixture { fixture in
            try fixture.seed()
            let validState = try Data(contentsOf: fixture.stateURL)
            let model = fixture.makeModel()
            model.configureFocus(duration: 15)
            model.toggleFocus()
            let id = model.focus.id
            fixture.clock.advance(900)
            try Data("synthetic concurrent corruption".utf8).write(to: fixture.stateURL)
            model.logFinishedFocus()
            #expect(model.storageBlocked)
            #expect(model.state.checkIns.isEmpty)
            #expect(!model.focusWasLogged)
            #expect(model.focus.id == id)
            #expect(model.notice == nil)
            try validState.write(to: fixture.stateURL)
            model.retryStorage()
            model.logFinishedFocus()
            #expect(!model.storageBlocked)
            #expect(model.focusWasLogged)
            #expect(model.state.checkIns.map(\.id) == [id])
            fixture.makeModel().logFinishedFocus()
            #expect(try fixture.savedState().checkIns.map(\.id) == [id])
        }
    }

    @Test func failedProgressResetWithCorruptFocusPreservesStateHistoryAndSidecar() throws {
        try withModelFixture { fixture in
            var initial = fixture.syntheticState()
            initial.completedTaskIDs = ["local-task"]
            initial.checkIns = [CheckIn(track: .security, date: fixture.clock.date, minutes: 20)]
            try fixture.seed(initial)
            let model = fixture.makeModel()
            model.configureFocus(duration: 15, track: .go, taskID: "local-task", replaceTask: true)
            model.toggleFocus()
            fixture.clock.advance(60)
            let before = model.focus
            let stateBytes = try Data(contentsOf: fixture.stateURL)
            let corruptFocus = Data("synthetic concurrent timer corruption".utf8)
            try corruptFocus.write(to: fixture.focusURL)
            model.resetProgress()
            #expect(model.storageBlocked)
            #expect(model.issue != nil)
            #expect(model.state == initial)
            #expect(model.focus == before)
            #expect(model.notice == nil)
            #expect(try Data(contentsOf: fixture.stateURL) == stateBytes)
            #expect(try Data(contentsOf: fixture.focusURL) == corruptFocus)
        }
    }
}
