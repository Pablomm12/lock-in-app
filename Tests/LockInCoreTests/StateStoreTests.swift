import Foundation
import Testing
@testable import LockInCore

private func storedSample() -> AppState {
    AppState(
        plan: StudyPlan(title: "Synthetic preparation", tasks: [
            PlanTask(id: "task-a", title: "Explore actors", track: .agentic, week: 1),
            PlanTask(id: "task-b", title: "Review a service", track: .sysdesign, week: 2, sourceCompleted: true)
        ]),
        selectedWeek: 2,
        completedTaskIDs: ["task-a"],
        checkIns: [CheckIn(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            taskID: "task-a", track: .agentic,
            date: Date(timeIntervalSinceReferenceDate: 10_000.25), minutes: 25,
            note: "A synthetic session"
        )],
        weeklyGoalMinutes: 300
    )
}

private func withStateStore(_ body: (StateStore, URL) throws -> Void) throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("nested/state.json")
    try body(StateStore(url: url), url)
}

@Test func absentStateIsNilAndDoesNotCreateAnything() throws {
    try withStateStore { store, url in
        let loaded = try store.load()
        #expect(loaded == nil)
        #expect(!FileManager.default.fileExists(atPath: url.path))
        #expect(!FileManager.default.fileExists(atPath: url.deletingLastPathComponent().path))
    }
}

@Test func stateRoundTripsAndAtomicallyReplacesExistingState() throws {
    try withStateStore { store, url in
        let initial = storedSample()
        try store.save(initial)
        #expect(try store.load() == initial)

        var updated = initial
        updated.completedTaskIDs.insert("task-b")
        updated.checkIns.append(CheckIn(track: .career, date: .distantPast, minutes: 15))
        try store.save(updated)
        #expect(try StateStore(url: url).load() == updated)
        #expect(try JSONDecoder().decode(AppState.self, from: Data(contentsOf: url)) == updated)
        #expect(try FileManager.default.contentsOfDirectory(atPath: url.deletingLastPathComponent().path) == ["state.json"])
    }
}

@Test(arguments: ["", "not JSON", "[]", "{}", "{\"schemaVersion\":\"1\"}", "{\"schemaVersion\":1}"])
func corruptStateIsReportedAndCannotBeOverwritten(json: String) throws {
    try withStateStore { store, url in
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let bytes = Data(json.utf8)
        try bytes.write(to: url)
        #expect(throws: StateStoreError.corrupt) { try store.load() }
        #expect(throws: StateStoreError.corrupt) { try store.save(storedSample()) }
        #expect(try Data(contentsOf: url) == bytes)
    }
}

@Test(arguments: [-1, 0, 2, Int.max])
func unknownSchemaIsReportedBeforeDecodingPayload(version: Int) throws {
    try withStateStore { store, url in
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let bytes = Data("{\"schemaVersion\":\(version),\"futurePayload\":true}".utf8)
        try bytes.write(to: url)
        #expect(throws: StateStoreError.unsupportedSchemaVersion(version)) { try store.load() }
        #expect(throws: StateStoreError.unsupportedSchemaVersion(version)) { try store.save(storedSample()) }
        #expect(try Data(contentsOf: url) == bytes)
    }
}

@Test func unreadableDirectoryIsNotMissingState() throws {
    try withStateStore { store, url in
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        #expect(throws: StateStoreError.unreadable) { try store.load() }
        #expect(throws: StateStoreError.unreadable) { try store.save(storedSample()) }
        #expect(try url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true)
    }
}

@Test func brokenSymbolicLinkIsNotMissingState() throws {
    try withStateStore { store, url in
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: url, withDestinationURL: url.appendingPathExtension("absent"))
        #expect(throws: StateStoreError.unreadable) { try store.load() }
        #expect(throws: StateStoreError.unreadable) { try store.save(storedSample()) }
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: url.path) == url.appendingPathExtension("absent").path)
    }
}

@Test func remoteURLsAreRejectedWithoutReadingThem() throws {
    let store = StateStore(url: URL(string: "https://example.invalid/state.json")!)
    #expect(throws: StateStoreError.unreadable) { try store.load() }
    #expect(throws: StateStoreError.unreadable) { try store.save(storedSample()) }
}

private enum InvalidStateCase: String, CaseIterable {
    case selectedWeek, goal, taskWeek, taskID, taskTitle, duplicateTask, completionID
    case minutes, date, checkInTaskID, duplicateCheckIn, totalMinutes

    func apply(to state: inout AppState) {
        switch self {
        case .selectedWeek: state.selectedWeek = 0
        case .goal: state.weeklyGoalMinutes = -1
        case .taskWeek: state.plan.tasks[0].week = 0
        case .taskID: state.plan.tasks[0].id = " \n"
        case .taskTitle: state.plan.tasks[0].title = " "
        case .duplicateTask: state.plan.tasks.append(state.plan.tasks[0])
        case .completionID: state.completedTaskIDs.insert("")
        case .minutes: state.checkIns[0].minutes = -1
        case .date: state.checkIns[0].date = Date(timeIntervalSinceReferenceDate: .infinity)
        case .checkInTaskID: state.checkIns[0].taskID = " "
        case .duplicateCheckIn: state.checkIns.append(state.checkIns[0])
        case .totalMinutes: state.checkIns.append(CheckIn(track: .go, minutes: Int.max))
        }
    }
}

@Test(arguments: InvalidStateCase.allCases)
private func invalidProposedStatePreservesExistingBytes(invalid: InvalidStateCase) throws {
    try withStateStore { store, url in
        let initial = storedSample()
        try store.save(initial)
        let bytes = try Data(contentsOf: url)
        var proposed = initial
        invalid.apply(to: &proposed)
        #expect(throws: StateStoreError.self) { try store.save(proposed) }
        #expect(try Data(contentsOf: url) == bytes)
        #expect(try store.load() == initial)
    }
}

@Test func invalidPersistedValuesAreRejectedAndPreserved() throws {
    try withStateStore { store, url in
        try store.save(storedSample())
        var invalid = storedSample()
        invalid.selectedWeek = -1
        let bytes = try JSONEncoder().encode(invalid)
        try bytes.write(to: url)
        let error = StateStoreError.invalidState("The selected week must be positive.")
        #expect(throws: error) { try store.load() }
        #expect(throws: error) { try store.save(storedSample()) }
        #expect(try Data(contentsOf: url) == bytes)
    }
}

@Test func unsupportedProposedSchemaDoesNotCreateState() throws {
    try withStateStore { store, url in
        var state = storedSample()
        state.schemaVersion = 2
        #expect(throws: StateStoreError.unsupportedSchemaVersion(2)) { try store.save(state) }
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }
}

@Test func historyMayReferToPreviousPlanAndEmptyPlansAreValid() throws {
    try withStateStore { store, _ in
        var state = storedSample()
        state.plan.tasks = []
        state.weeklyGoalMinutes = 0
        state.checkIns[0].minutes = 0
        try store.save(state)
        #expect(try store.load() == state)
    }
}

@Test func defaultStateURLUsesApplicationSupport() {
    #expect(StateStore.defaultURL == URL.applicationSupportDirectory.appendingPathComponent("LockIn/state.json"))
    #expect(StateStore.defaultURL.isFileURL)
}
