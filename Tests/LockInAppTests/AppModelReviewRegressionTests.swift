import Foundation
import Testing
import LockInCore
@testable import LockInApp

@Suite @MainActor
struct AppModelReviewRegressionTests {
    @Test func rejectedFocusRecordNeverReplacesTheSafeDefaultVisibleToViews() throws {
        try withModelFixture { fixture in
            let initial = fixture.syntheticState()
            try fixture.seed(initial)
            var invalid = FocusRecord()
            invalid.id = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
            invalid.duration = Int.max
            invalid.track = .go
            invalid.taskID = "local-task"
            // The nested session is valid, but its outer display duration is unsafe.
            try fixture.writeFocus(invalid)
            let stateBytes = try Data(contentsOf: fixture.stateURL)
            let focusBytes = try Data(contentsOf: fixture.focusURL)

            let model = fixture.makeModel()
            #expect(model.storageBlocked)
            #expect(model.state == initial)
            #expect(model.focus.duration == 25)
            #expect(model.focus.id != invalid.id)
            #expect(model.focus.track == .agentic)
            #expect(model.focus.taskID == nil)
            #expect(!model.focus.hasStarted)
            #expect(!model.focus.session.isRunning)
            #expect(model.focus.session.remainingSeconds(at: fixture.clock.date) == 1_500)
            #expect(try Data(contentsOf: fixture.stateURL) == stateBytes)
            #expect(try Data(contentsOf: fixture.focusURL) == focusBytes)
        }
    }

    @Test func recentDaysCountEachLogOnceAcrossSantiagoMidnightDSTChange() throws {
        try withModelFixture { fixture in
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = try #require(TimeZone(identifier: "America/Santiago"))
            calendar.firstWeekday = 2
            calendar.minimumDaysInFirstWeek = 4
            let formatter = ISO8601DateFormatter()
            fixture.clock.date = try #require(formatter.date(from: "2026-09-07T15:00:00Z"))
            let logDate = try #require(formatter.date(from: "2026-09-07T03:30:00Z"))
            var initial = fixture.syntheticState()
            initial.checkIns = [CheckIn(track: .go, date: logDate, minutes: 20, note: "Synthetic DST session")]
            try fixture.seed(initial)

            let model = AppModel(url: fixture.stateURL, now: { fixture.clock.date }, calendar: calendar)
            let days = model.recentDays
            let identities = days.map(\.id)
            #expect(!model.storageBlocked)
            #expect(model.summary.weeklyMinutes == 20)
            #expect(days.reduce(0) { $0 + $1.minutes } == 20)
            #expect(days.filter { $0.minutes > 0 }.count == 1)
            #expect(days.last?.minutes == 20)
            #expect(days.dropLast().allSatisfy { $0.minutes == 0 })
            #expect(identities.count == 7)
            #expect(Set(identities).count == 7)
            #expect(identities == identities.sorted())
            #expect(identities.last == calendar.startOfDay(for: fixture.clock.date))
            #expect(days.allSatisfy { $0.date == calendar.startOfDay(for: $0.date) })
        }
    }
}
