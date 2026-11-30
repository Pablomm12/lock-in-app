import Foundation
import Testing
@testable import LockInCore

private let restoreDate = Date(timeIntervalSince1970: 1_796_040_000)

private func restoreSample(_ title: String = "Synthetic backup") -> AppState {
    AppState(
        plan: StudyPlan(title: title, tasks: [
            PlanTask(id: "a", title: "Read actor notes", track: .agentic, week: 1),
            PlanTask(id: "b", title: "Review service boundaries", track: .sysdesign, week: 2, sourceCompleted: true),
            PlanTask(id: "c", title: "Practice Go", track: .go, week: 2)
        ]), selectedWeek: 2, completedTaskIDs: ["a", "b", "previous-plan-task"],
        checkIns: [CheckIn(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000009")!, taskID: "a", track: .agentic,
            date: restoreDate.addingTimeInterval(-600), minutes: 75, note: "Synthetic log"
        )], weeklyGoalMinutes: 420
    )
}

private func restoreJSON(_ state: AppState) throws -> Data { try JSONEncoder().encode(state) }

private struct RestoreFixture {
    let directory: URL
    var url: URL { directory.appendingPathComponent("storage/state.json") }
    var engine: BackupRestore { BackupRestore(storeURL: url) }
    var store: StateStore { StateStore(url: url) }
    func entries() throws -> [String] { try FileManager.default.subpathsOfDirectory(atPath: directory.path).sorted() }
    func backups() throws -> [URL] {
        try entries().filter { $0.hasSuffix(".backup") }.map { directory.appendingPathComponent($0) }
    }
    func put(_ bytes: Data) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try bytes.write(to: url)
    }
}

private func withRestoreFixture(_ body: (RestoreFixture) throws -> Void) throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    try body(RestoreFixture(directory: directory))
}

@Test func restoreExportRoundtripReloadsHistoryAndSummarizesEffectiveCompletion() throws {
    try withRestoreFixture { f in
        let state = restoreSample()
        let bytes = try restoreJSON(state) // Same Codable format as AppModel.exportData().
        #expect(try StateStore.decode(bytes) == state)
        let preview = try f.engine.preview(data: bytes)
        #expect(preview.current == nil)
        #expect(preview.replacement.planTitle == state.plan.title)
        #expect(preview.replacement.taskCount == 3)
        #expect(preview.replacement.completedTaskCount == 2)
        #expect(preview.replacement.savedCompletionCount == 3)
        #expect(preview.replacement.logCount == 1)
        #expect(preview.replacement.loggedMinutes == 75)
        #expect(preview.replacement.weeks == [1, 2])
        #expect(preview.replacement.selectedWeek == 2)
        #expect(preview.replacement.weeklyGoalMinutes == 420)
        let receipt = try f.engine.apply(preview, at: restoreDate)
        #expect(receipt.state == state)
        #expect(receipt.state.completedTaskIDs == state.completedTaskIDs)
        #expect(receipt.state.checkIns == state.checkIns)
        #expect(receipt.appliedAt == restoreDate)
        #expect(receipt.rollbackFileName == nil)
        #expect(try f.store.load() == state)
        #expect(try f.backups().isEmpty)
    }
}

@Test(arguments: [false, true])
func restorePreviewCancellationDoesNotWriteOrCreateDirectories(existing: Bool) throws {
    try withRestoreFixture { f in
        if existing { try f.store.save(restoreSample("Current")) }
        let before = try f.entries()
        let original = existing ? try Data(contentsOf: f.url) : nil
        let preview = try f.engine.preview(data: restoreJSON(restoreSample()))
        #expect(preview.retentionDescription.contains("Focus timer"))
        #expect(preview.retentionDescription.contains("source connection"))
        #expect(try f.entries() == before)
        if let original { #expect(try Data(contentsOf: f.url) == original) }
    }
}

@Test func restoreSelectedFilePreviewIsBoundedReadOnlyAndDoesNotRetainSourcePath() throws {
    try withRestoreFixture { f in
        let selected = f.directory.appendingPathComponent("selected.json")
        let bytes = try restoreJSON(restoreSample())
        try bytes.write(to: selected)
        let before = try f.entries()
        let preview = try f.engine.preview(fileURL: selected)
        #expect(try f.entries() == before)
        try FileManager.default.removeItem(at: selected)
        let receipt = try f.engine.apply(preview, at: restoreDate)
        #expect(receipt.state == restoreSample())
        #expect(!(try String(contentsOf: f.url, encoding: .utf8)).contains(f.directory.path))
    }
}

@Test(arguments: ["", "not JSON", "[]", "{}", "{\"schemaVersion\":1}", "{\"schemaVersion\":\"1\"}"])
func restoreRejectsMalformedBackupsWithoutWrites(json: String) throws {
    try withRestoreFixture { f in
        #expect(throws: BackupRestoreError.invalidBackup(.corrupt)) { try f.engine.preview(data: Data(json.utf8)) }
        let entries = try f.entries()
        #expect(entries.isEmpty)
    }
}

@Test(arguments: [-1, 0, 2, Int.max])
func restoreChecksExplicitSchemaBeforePayload(version: Int) throws {
    try withRestoreFixture { f in
        #expect(throws: BackupRestoreError.invalidBackup(.unsupportedSchemaVersion(version))) {
            try f.engine.preview(data: Data("{\"schemaVersion\":\(version),\"future\":true}".utf8))
        }
        let entries = try f.entries()
        #expect(entries.isEmpty)
    }
}

private enum RestoreInvalid: CaseIterable {
    case week, task, duplicateTask, completion, goal, minutes, duplicateLog, overflow, play
    func change(_ state: inout AppState) throws {
        switch self {
        case .week: state.selectedWeek = 0
        case .task: state.plan.tasks[0].title = " "
        case .duplicateTask: state.plan.tasks.append(state.plan.tasks[0])
        case .completion: state.completedTaskIDs.insert("")
        case .goal: state.weeklyGoalMinutes = -1
        case .minutes: state.checkIns[0].minutes = -1
        case .duplicateLog: state.checkIns.append(state.checkIns[0])
        case .overflow: state.checkIns.append(CheckIn(track: .go, date: restoreDate, minutes: Int.max))
        case .play:
            // Codable can construct states that the public PlayBalance methods never produce.
            var object = try #require(JSONSerialization.jsonObject(with: restoreJSON(state)) as? [String: Any])
            object["playBalance"] = ["allowanceMinutes": 1, "playedSeconds": 0, "creditedIntervals": []]
            state = try JSONDecoder().decode(AppState.self, from: JSONSerialization.data(withJSONObject: object))
        }
    }
}

@Test(arguments: RestoreInvalid.allCases)
private func restoreUsesExistingSemanticValidation(invalid: RestoreInvalid) throws {
    try withRestoreFixture { f in
        try f.store.save(restoreSample("Current"))
        let before = try Data(contentsOf: f.url)
        var incoming = restoreSample()
        try invalid.change(&incoming)
        #expect(throws: BackupRestoreError.self) { try f.engine.preview(data: restoreJSON(incoming)) }
        #expect(try Data(contentsOf: f.url) == before)
        #expect(try f.backups().isEmpty)
    }
}

@Test func restoreSizeLimitAcceptsBoundaryAndRejectsDataAndFileAboveIt() throws {
    try withRestoreFixture { f in
        var data = try restoreJSON(restoreSample())
        data.append(Data(repeating: 0x20, count: BackupRestore.maximumBackupBytes - data.count))
        _ = try f.engine.preview(data: data)
        data.append(0x20)
        #expect(throws: BackupRestoreError.backupTooLarge) { try f.engine.preview(data: data) }
        let selected = f.directory.appendingPathComponent("large.json")
        try data.write(to: selected)
        #expect(throws: BackupRestoreError.backupTooLarge) { try f.engine.preview(fileURL: selected) }
        #expect(try f.backups().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: f.url.path))
    }
}

@Test func restoreRefusesExpandedCandidateBeforeShowingPreview() throws {
    try withRestoreFixture { f in
        var incoming = restoreSample()
        // Pretty-printing expands quotes/control escapes; leave no room for formatting.
        incoming.plan.title = String(repeating: "x", count: BackupRestore.maximumBackupBytes - 800)
        let data = try restoreJSON(incoming)
        #expect(data.count <= BackupRestore.maximumBackupBytes)
        #expect(throws: BackupRestoreError.backupTooLarge) { try f.engine.preview(data: data) }
        #expect(try f.entries().isEmpty)
    }
}

@Test func restoreKeepsExactOriginalBytesInIndependentTimestampedRollbackCopy() throws {
    try withRestoreFixture { f in
        // Noncanonical whitespace/unknown fields must survive in rollback, byte for byte.
        var original = try restoreJSON(restoreSample("Original"))
        original.removeLast()
        original.append(contentsOf: ",\"futureOptionalField\": true} \n\t".utf8)
        try f.put(original)
        let preview = try f.engine.preview(data: restoreJSON(restoreSample("Replacement")))
        #expect(preview.current?.planTitle == "Original")
        #expect(preview.retentionDescription.contains("timestamped rollback"))
        let receipt = try f.engine.apply(preview, at: restoreDate)
        let name = try #require(receipt.rollbackFileName)
        #expect(name.contains("state.restore-2026-11-"))
        #expect(!name.contains("/"))
        let backup = f.url.deletingLastPathComponent().appendingPathComponent(name)
        #expect(try Data(contentsOf: backup) == original)
        #expect(try backup.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]).isRegularFile == true)
        #expect(try backup.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == false)
        try f.store.save(restoreSample("Later save"))
        #expect(try Data(contentsOf: backup) == original)
    }
}

private func lockedRestorePlay() throws -> PlayBalance {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    var play = PlayBalance()
    let start = restoreDate.addingTimeInterval(-20_000)
    try play.start(at: start)
    try play.changeAllowance(to: 300, at: start.addingTimeInterval(10), calendar: calendar)
    try play.settle(at: restoreDate)
    let lock = try #require(play.recoveryStartedAt)
    try play.creditWork(from: lock, to: lock.addingTimeInterval(900), now: restoreDate)
    return play
}

private enum IncomingRestorePlay: CaseIterable { case missing, older, recovered }

@Test(arguments: IncomingRestorePlay.allCases)
private func restoreRetainsLocalPlayLedgerAndWeeklyEditLimitWithoutCreditingImportedLogs(incomingPlay: IncomingRestorePlay) throws {
    try withRestoreFixture { f in
        var local = restoreSample("Local")
        local.playBalance = try lockedRestorePlay()
        try f.store.save(local)
        var incoming = restoreSample()
        switch incomingPlay {
        case .missing: incoming.playBalance = nil
        case .older: incoming.playBalance = PlayBalance()
        case .recovered:
            var recovered = PlayBalance()
            try recovered.start(at: restoreDate.addingTimeInterval(-40_000))
            try recovered.settle(at: restoreDate)
            let lock = try #require(recovered.recoveryStartedAt)
            try recovered.creditWork(from: lock, to: lock.addingTimeInterval(PlayBalance.recoverySeconds), now: restoreDate)
            #expect(recovered.lastRecoveredAt != nil)
            incoming.playBalance = recovered
        }
        incoming.checkIns = [CheckIn(track: .career, date: restoreDate, minutes: 480)]
        let preview = try f.engine.preview(data: restoreJSON(incoming))
        #expect(preview.retainsLocalPlayBalance)
        #expect(preview.retentionDescription.contains("weekly change history"))
        let receipt = try f.engine.apply(preview, at: restoreDate)
        let play = try #require(receipt.state.playBalance)
        #expect(play == local.playBalance)
        #expect(play.isLocked)
        #expect(play.creditedSeconds == 900)
        #expect(play.pendingAllowanceMinutes == 300)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        #expect(!play.mayChangeAllowance(at: restoreDate, calendar: calendar))
        #expect(try f.store.load()?.playBalance == local.playBalance)
        #expect(receipt.state.checkIns == incoming.checkIns)
    }
}

@Test func restoreRejectsInvalidIncomingLedgerEvenWhenLocalLedgerWouldBeRetained() throws {
    try withRestoreFixture { f in
        var local = restoreSample("Local")
        local.playBalance = try lockedRestorePlay()
        try f.store.save(local)
        let original = try Data(contentsOf: f.url)
        var incoming = restoreSample()
        try RestoreInvalid.play.change(&incoming)
        #expect(throws: BackupRestoreError.invalidBackup(.invalidState("The play balance is invalid."))) {
            try f.engine.preview(data: restoreJSON(incoming))
        }
        #expect(try Data(contentsOf: f.url) == original)
        #expect(try f.backups().isEmpty)
    }
}

@Test func restoreDoesNotSettleAnElapsedLocalPlayTimer() throws {
    try withRestoreFixture { f in
        var local = restoreSample("Local")
        var play = PlayBalance()
        try play.start(at: restoreDate.addingTimeInterval(-40_000))
        local.playBalance = play
        try f.store.save(local)
        let preview = try f.engine.preview(data: restoreJSON(restoreSample()))
        #expect(try f.engine.apply(preview, at: restoreDate).state.playBalance == play)
    }
}

@Test(arguments: [false, true])
func restoreImportsValidLedgerWhenLocalLedgerIsAbsent(existingLegacy: Bool) throws {
    try withRestoreFixture { f in
        if existingLegacy { try f.store.save(restoreSample("Legacy")) }
        var incoming = restoreSample()
        incoming.playBalance = try lockedRestorePlay()
        let preview = try f.engine.preview(data: restoreJSON(incoming))
        #expect(!preview.retainsLocalPlayBalance)
        #expect(try f.engine.apply(preview, at: restoreDate).state.playBalance == incoming.playBalance)
    }
}

private enum RestoreChange: CaseIterable { case log, play, bytesOnly, removed, appeared }

@Test(arguments: RestoreChange.allCases)
private func restoreStalePreviewRefusesAnyCurrentByteChange(change: RestoreChange) throws {
    try withRestoreFixture { f in
        var local = restoreSample("Local")
        if change != .appeared { try f.store.save(local) }
        let preview = try f.engine.preview(data: restoreJSON(restoreSample()))
        switch change {
        case .log:
            local.checkIns.append(CheckIn(track: .security, date: restoreDate, minutes: 10))
            try f.store.save(local)
        case .play:
            var play = PlayBalance()
            try play.start(at: restoreDate)
            local.playBalance = play
            try f.store.save(local)
        case .bytesOnly:
            var bytes = try Data(contentsOf: f.url)
            bytes.append(0x20)
            try bytes.write(to: f.url)
        case .removed: try FileManager.default.removeItem(at: f.url)
        case .appeared: try f.store.save(local)
        }
        let entries = try f.entries()
        #expect(throws: BackupRestoreError.stalePreview) { try f.engine.apply(preview, at: restoreDate) }
        #expect(try f.entries() == entries)
        #expect(try f.backups().isEmpty)
        let refreshed = try f.engine.preview(data: restoreJSON(restoreSample()))
        _ = try f.engine.apply(refreshed, at: restoreDate)
    }
}

@Test(arguments: ["not JSON", "{\"schemaVersion\":7}", "{\"schemaVersion\":1}"])
func restoreNeverReplacesCorruptOrFutureExistingState(json: String) throws {
    try withRestoreFixture { f in
        let original = Data(json.utf8)
        try f.put(original)
        #expect(throws: BackupRestoreError.self) { try f.engine.preview(data: restoreJSON(restoreSample())) }
        #expect(try Data(contentsOf: f.url) == original)
        #expect(try f.backups().isEmpty)
    }
}

@Test func restoreRevalidatesExistingStateAtCommitAndPreservesBadBytes() throws {
    try withRestoreFixture { f in
        try f.store.save(restoreSample("Local"))
        let preview = try f.engine.preview(data: restoreJSON(restoreSample()))
        var invalid = restoreSample("Invalid local")
        invalid.weeklyGoalMinutes = -1
        let original = try restoreJSON(invalid)
        try f.put(original)
        #expect(throws: BackupRestoreError.existingStateUnavailable(.invalidState("The weekly goal cannot be negative."))) {
            try f.engine.apply(preview, at: restoreDate)
        }
        #expect(try Data(contentsOf: f.url) == original)
        #expect(try f.backups().isEmpty)
    }
}

@Test func restoreRefusesOversizedExistingStateWithoutMutation() throws {
    try withRestoreFixture { f in
        let original = Data(repeating: 0x20, count: BackupRestore.maximumBackupBytes + 1)
        try f.put(original)
        #expect(throws: BackupRestoreError.existingStateTooLarge) { try f.engine.preview(data: restoreJSON(restoreSample())) }
        #expect(try Data(contentsOf: f.url) == original)
        #expect(try f.backups().isEmpty)
    }
}

@Test(arguments: [false, true])
func restoreRefusesDirectoryAndSymbolicLinkState(link: Bool) throws {
    try withRestoreFixture { f in
        if link {
            try FileManager.default.createDirectory(at: f.url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.createSymbolicLink(at: f.url, withDestinationURL: f.directory.appendingPathComponent("absent"))
        } else { try FileManager.default.createDirectory(at: f.url, withIntermediateDirectories: true) }
        let entries = try f.entries()
        #expect(throws: BackupRestoreError.existingStateUnavailable(.unreadable)) {
            try f.engine.preview(data: restoreJSON(restoreSample()))
        }
        #expect(try f.entries() == entries)
    }
}

@Test func restoreRejectsNonFileOrMissingSelectedURLsAndCrossStorePreviews() throws {
    try withRestoreFixture { f in
        #expect(throws: BackupRestoreError.unreadableBackup) {
            try f.engine.preview(fileURL: URL(string: "https://example.invalid/backup.json")!)
        }
        #expect(throws: BackupRestoreError.unreadableBackup) { try f.engine.preview(fileURL: f.directory.appendingPathComponent("absent")) }
        let preview = try f.engine.preview(data: restoreJSON(restoreSample()))
        let other = BackupRestore(storeURL: f.directory.appendingPathComponent("other.json"))
        #expect(throws: BackupRestoreError.differentStore) { try other.apply(preview, at: restoreDate) }
        #expect(throws: BackupRestoreError.invalidDate) { try f.engine.apply(preview, at: Date(timeIntervalSince1970: .infinity)) }
        #expect(try f.entries().isEmpty)
    }
}

@Test func restoreRepeatedAppliesKeepUniqueCopiesEvenWithTheSameInjectedDate() throws {
    try withRestoreFixture { f in
        try f.store.save(restoreSample("Original"))
        let firstBytes = try Data(contentsOf: f.url)
        let first = try f.engine.apply(f.engine.preview(data: restoreJSON(restoreSample("Second"))), at: restoreDate)
        let secondBytes = try Data(contentsOf: f.url)
        let second = try f.engine.apply(f.engine.preview(data: restoreJSON(restoreSample("Third"))), at: restoreDate)
        #expect(first.rollbackFileName != second.rollbackFileName)
        let backups = try f.backups()
        #expect(backups.count == 2)
        let contents = try backups.map { try Data(contentsOf: $0) }
        #expect(contents.contains(firstBytes))
        #expect(contents.contains(secondBytes))
    }
}

@Test func restoreDoesNotAlterFocusOrSourceMetadata() throws {
    try withRestoreFixture { f in
        try f.store.save(restoreSample("Local"))
        let focus = f.url.appendingPathExtension("focus.json")
        let source = f.url.appendingPathExtension("source-metadata")
        let focusBytes = Data("synthetic idle sidecar bytes".utf8)
        let sourceBytes = Data("synthetic independent source bytes".utf8)
        try focusBytes.write(to: focus)
        try sourceBytes.write(to: source)
        _ = try f.engine.apply(f.engine.preview(data: restoreJSON(restoreSample())), at: restoreDate)
        #expect(try Data(contentsOf: focus) == focusBytes)
        #expect(try Data(contentsOf: source) == sourceBytes)
    }
}

@Test func restoreMissingStateWriteFailureDoesNotClaimSuccessOrCreateState() throws {
    try withRestoreFixture { f in
        let preview = try f.engine.preview(data: restoreJSON(restoreSample()))
        // A real filesystem failure: the missing store's parent is now a regular file.
        let blocker = Data("synthetic parent blocker".utf8)
        try blocker.write(to: f.url.deletingLastPathComponent())
        #expect(throws: BackupRestoreError.self) { try f.engine.apply(preview, at: restoreDate) }
        #expect(try Data(contentsOf: f.url.deletingLastPathComponent()) == blocker)
        #expect(try f.backups().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: f.url.path))
    }
}

private enum RestoreFault: CaseIterable {
    case rollbackWrite, rollbackContents, rollbackRead, replacementWrite, reload, concurrentChange
}

private struct FaultingRestoreFiles: BackupRestoreFileSystem {
    let fault: RestoreFault
    let stateURL: URL
    let concurrentBytes: Data
    private var real: LocalBackupRestoreFileSystem { LocalBackupRestoreFileSystem() }
    func read(_ url: URL, maximumBytes: Int) throws -> Data? {
        if fault == .rollbackRead, url.pathExtension == "backup" { throw BackupRestoreFileError.unreadable }
        let data = try real.read(url, maximumBytes: maximumBytes)
        if fault == .reload, url == stateURL, let data,
           try StateStore.decode(data).plan.title == "Replacement" { throw BackupRestoreFileError.unreadable }
        return data
    }
    func writeRollback(_ data: Data, to url: URL) throws {
        if fault == .rollbackWrite { throw CocoaError(.fileWriteOutOfSpace) }
        try real.writeRollback(fault == .rollbackContents ? Data("damaged copy".utf8) : data, to: url)
        if fault == .concurrentChange { try concurrentBytes.write(to: stateURL, options: .atomic) }
    }
    func replaceState(_ data: Data, at url: URL) throws {
        if fault == .replacementWrite { throw CocoaError(.fileWriteOutOfSpace) }
        try real.replaceState(data, at: url)
    }
}

@Test(arguments: RestoreFault.allCases)
private func restoreFaultsNeverReportSuccessAndRetainOriginalOrCompletedBackup(fault: RestoreFault) throws {
    try withRestoreFixture { f in
        try f.store.save(restoreSample("Original"))
        let original = try Data(contentsOf: f.url)
        let concurrentBytes = try restoreJSON(restoreSample("Concurrent writer"))
        let engine = BackupRestore(storeURL: f.url, files: FaultingRestoreFiles(
            fault: fault, stateURL: f.url, concurrentBytes: concurrentBytes
        ))
        let preview = try engine.preview(data: restoreJSON(restoreSample("Replacement")))
        let expected: BackupRestoreError
        switch fault {
        case .rollbackWrite, .rollbackContents, .rollbackRead: expected = .rollbackFailed
        case .replacementWrite: expected = .replacementFailed
        case .reload: expected = .replacementUnverified
        case .concurrentChange: expected = .stalePreview
        }
        #expect(throws: expected) { try engine.apply(preview, at: restoreDate) }
        let backups = try f.backups()
        if fault == .reload {
            #expect(try f.store.load()?.plan.title == "Replacement")
        } else {
            #expect(try Data(contentsOf: f.url) == (fault == .concurrentChange ? concurrentBytes : original))
        }
        if fault == .rollbackWrite { #expect(backups.isEmpty) }
        else {
            #expect(backups.count == 1)
            if fault != .rollbackContents { #expect(try Data(contentsOf: backups[0]) == original) }
        }
    }
}

@Test func rollbackWriterRefusesToOverwriteAnExistingCopy() throws {
    try withRestoreFixture { f in
        let backup = f.directory.appendingPathComponent("existing.backup")
        let original = Data("first bytes".utf8)
        try original.write(to: backup)
        #expect(throws: (any Error).self) {
            try LocalBackupRestoreFileSystem().writeRollback(Data("second bytes".utf8), to: backup)
        }
        #expect(try Data(contentsOf: backup) == original)
    }
}
