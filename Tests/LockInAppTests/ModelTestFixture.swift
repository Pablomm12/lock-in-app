import Foundation
import Testing
import LockInCore
@testable import LockInApp

@MainActor
final class ModelTestClock {
    var date: Date

    init(date: Date) { self.date = date }

    func advance(_ seconds: TimeInterval) {
        date = date.addingTimeInterval(seconds)
    }
}

@MainActor
struct ModelTestFixture {
    let directory: URL
    let stateURL: URL
    let focusURL: URL
    let clock: ModelTestClock
    let calendar: Calendar

    init() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("LockInAppTests-\(UUID().uuidString)")
        stateURL = directory.appendingPathComponent("state.json")
        focusURL = directory.appendingPathComponent("state.focus.json")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: -5 * 3_600)!
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        self.calendar = calendar
        clock = ModelTestClock(date: calendar.date(from: DateComponents(year: 2026, month: 1, day: 5, hour: 12))!)
    }

    func makeModel() -> AppModel {
        AppModel(url: stateURL, now: { clock.date }, calendar: calendar)
    }

    func seed(_ state: AppState? = nil) throws {
        try StateStore(url: stateURL).save(state ?? syntheticState())
    }

    func savedState() throws -> AppState {
        let state = try StateStore(url: stateURL).load()
        return try #require(state)
    }

    func writeFocus(_ focus: FocusRecord) throws {
        try JSONEncoder().encode(focus).write(to: focusURL, options: .atomic)
    }

    func syntheticState() -> AppState {
        AppState(
            plan: StudyPlan(title: "Synthetic practice", tasks: [
                PlanTask(id: "local-task", title: "Explore a small service", track: .go, week: 1),
                PlanTask(id: "source-task", title: "Read a threat model", track: .security, week: 1, sourceCompleted: true),
                PlanTask(id: "later-task", title: "Sketch a system", track: .sysdesign, week: 2)
            ]),
            weeklyGoalMinutes: 180
        )
    }
}

@MainActor
func withModelFixture(_ body: (ModelTestFixture) throws -> Void) throws {
    let fixture = try ModelTestFixture()
    defer { try? FileManager.default.removeItem(at: fixture.directory) }
    try body(fixture)
}
