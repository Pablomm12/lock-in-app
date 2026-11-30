import Foundation
import Testing
@testable import LockInCore

private func calendar(timeZone: String = "UTC", firstWeekday: Int = 2) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: timeZone)!
    calendar.firstWeekday = firstWeekday
    calendar.minimumDaysInFirstWeek = 4
    return calendar
}

private func date(_ string: String) -> Date {
    ISO8601DateFormatter().date(from: string)!
}

private func log(_ timestamp: String, _ minutes: Int, id: UUID = UUID(), taskID: String? = nil) -> CheckIn {
    CheckIn(id: id, taskID: taskID, track: .go, date: date(timestamp), minutes: minutes)
}

private var plan: StudyPlan {
    StudyPlan(title: "Synthetic practice", tasks: [
        PlanTask(id: "a", title: "Explore", track: .agentic, week: 1, sourceCompleted: true),
        PlanTask(id: "b", title: "Build", track: .agentic, week: 1),
        PlanTask(id: "c", title: "Review", track: .go, week: 1),
        PlanTask(id: "d", title: "Model", track: .security, week: 2, sourceCompleted: true),
        PlanTask(id: "e", title: "Write", track: .career, week: 2)
    ])
}

@Test func combinesSourceAndLocalCompletionWithoutDoubleCountingOrStaleIDs() {
    let state = AppState(plan: plan, completedTaskIDs: ["a", "b", "removed"])
    let summary = ProgressSummary(state: state, now: date("2026-03-10T12:00:00Z"), calendar: calendar())
    #expect(summary.completedCount == 3)
    #expect(summary.totalXP == 60)
    #expect(summary.trackProgress == [.agentic: 1, .security: 0, .sysdesign: 0, .go: 0, .career: 0])
    #expect(summary.weeklyMinutes == 0)
    #expect(summary.streak == 0)
}

@Test func trackProgressUsesSelectedWeekAndAllTracksHaveFractions() {
    var state = AppState(plan: plan)
    let now = date("2026-03-10T12:00:00Z")
    #expect(ProgressSummary(state: state, now: now, calendar: calendar()).trackProgress[.agentic] == 0.5)
    state.selectedWeek = 2
    let summary = ProgressSummary(state: state, now: now, calendar: calendar())
    #expect(summary.trackProgress[.security] == 1)
    #expect(summary.trackProgress[.agentic] == 0)
    #expect(summary.completedCount == 2)
    #expect(summary.totalXP == 40)
    state.selectedWeek = 99
    #expect(ProgressSummary(state: state, now: now, calendar: calendar()).trackProgress.values.allSatisfy { $0 == 0 })
}

@Test func handlesEmptyPlansAndDeduplicatesMalformedTaskIDs() {
    let now = date("2026-03-10T12:00:00Z")
    let empty = ProgressSummary(state: AppState(plan: StudyPlan(title: "Empty", tasks: [])), now: now, calendar: calendar())
    #expect(empty.totalXP == 0 && empty.completedCount == 0 && empty.streak == 0 && empty.weeklyMinutes == 0)
    #expect(empty.trackProgress.count == 5)
    #expect(empty.trackProgress.values.allSatisfy { $0 == 0 })

    let malformed = StudyPlan(title: "Duplicate IDs", tasks: [
        PlanTask(id: "same", title: "First", track: .go, week: 1),
        PlanTask(id: "same", title: "Second", track: .career, week: 2, sourceCompleted: true)
    ])
    let summary = ProgressSummary(state: AppState(plan: malformed), now: now, calendar: calendar())
    #expect(summary.totalXP == 20)
    #expect(summary.completedCount == 1)
    #expect(summary.trackProgress[.go] == 1)
    #expect(summary.trackProgress[.career] == 0)
}

@Test func rewardsValidMinutesAndCompletionsIndependently() {
    let now = date("2026-03-10T12:00:00Z")
    let state = AppState(plan: plan, completedTaskIDs: ["a"], checkIns: [
        log("2020-01-01T10:00:00Z", 15, taskID: "a"),
        log("2026-03-10T10:00:00Z", 25, taskID: "c"),
        log("2026-03-10T11:00:00Z", 10, taskID: "c"),
        log("2026-03-10T12:00:00Z", 5, taskID: "unknown")
    ])
    let original = state
    let summary = ProgressSummary(state: state, now: now, calendar: calendar())
    #expect(summary.totalXP == 40 + 55)
    #expect(summary.weeklyMinutes == 40)
    #expect(summary.completedCount == 2)
    #expect(summary.trackProgress[.go] == 0)
    #expect(summary.streak == 1)
    #expect(state == original)
    #expect(summary == ProgressSummary(state: state, now: now, calendar: calendar()))
}

@Test func excludesInvalidMinutesDatesAndFutureLogsFromEveryActivityMetric() {
    let now = date("2026-03-10T12:00:00Z")
    var logs = [0, -1, Int.min, 1_441, Int.max].map { log("2026-03-10T10:00:00Z", $0) }
    logs += [
        log("2026-03-10T12:00:01Z", 30),
        log("2026-03-11T10:00:00Z", 30),
        CheckIn(track: .security, date: Date(timeIntervalSinceReferenceDate: .nan), minutes: 30),
        CheckIn(track: .security, date: Date(timeIntervalSinceReferenceDate: .infinity), minutes: 30),
        CheckIn(track: .security, date: Date(timeIntervalSinceReferenceDate: -.infinity), minutes: 30)
    ]
    let summary = ProgressSummary(state: AppState(plan: plan, checkIns: logs), now: now, calendar: calendar())
    #expect(summary.totalXP == 40)
    #expect(summary.weeklyMinutes == 0)
    #expect(summary.streak == 0)
}

@Test func acceptsMinuteRangeEndpointsAndDeduplicatesCheckInUUIDs() {
    let id = UUID()
    let now = date("2026-03-10T12:00:00Z")
    let state = AppState(plan: StudyPlan(title: "Empty", tasks: []), checkIns: [
        log("2026-03-10T08:00:00Z", 0, id: id),
        log("2026-03-10T09:00:00Z", 1, id: id),
        log("2026-03-10T10:00:00Z", 90, id: id),
        log("2026-03-10T11:00:00Z", 1_440)
    ])
    let summary = ProgressSummary(state: state, now: now, calendar: calendar())
    #expect(summary.totalXP == 1_441)
    #expect(summary.weeklyMinutes == 1_441)
    #expect(summary.streak == 1)
}

@Test func weeklyTotalsHonorCalendarWeekStartYearRolloverAndExactNow() {
    let now = date("2026-01-01T12:00:00Z")
    let state = AppState(plan: plan, selectedWeek: 99, checkIns: [
        log("2025-12-28T23:59:59Z", 3),
        log("2025-12-29T00:00:00Z", 11),
        log("2026-01-01T12:00:00Z", 7),
        log("2026-01-01T12:00:01Z", 13),
        log("2026-01-05T00:00:00Z", 17)
    ])
    let monday = ProgressSummary(state: state, now: now, calendar: calendar())
    let sunday = ProgressSummary(state: state, now: now, calendar: calendar(firstWeekday: 1))
    #expect(monday.weeklyMinutes == 18)
    #expect(sunday.weeklyMinutes == 21)
    #expect(monday.totalXP == 40 + 21)
}

@Test func streakCountsDistinctConsecutiveDaysAndAllowsYesterdayBeforeToday() {
    let now = date("2026-03-10T12:00:00Z")
    var state = AppState(plan: plan, checkIns: [
        log("2026-03-07T10:00:00Z", 15),
        log("2026-03-08T10:00:00Z", 15),
        log("2026-03-09T10:00:00Z", 15),
        log("2026-03-09T11:00:00Z", 15)
    ])
    #expect(ProgressSummary(state: state, now: now, calendar: calendar()).streak == 3)
    state.checkIns.append(log("2026-03-10T00:00:00Z", 15))
    #expect(ProgressSummary(state: state, now: now, calendar: calendar()).streak == 4)
    state.checkIns.removeAll { calendar().isDate($0.date, inSameDayAs: date("2026-03-08T12:00:00Z")) }
    #expect(ProgressSummary(state: state, now: now, calendar: calendar()).streak == 2)
    #expect(ProgressSummary(state: state, now: date("2026-03-12T00:00:00Z"), calendar: calendar()).streak == 0)
}

@Test func timeZoneControlsStreakDaysAndWeeklyBoundaries() {
    let now = date("2026-12-01T02:00:00Z")
    let state = AppState(plan: plan, checkIns: [
        log("2026-11-30T01:00:00Z", 10),
        log("2026-11-30T23:30:00Z", 20)
    ])
    let utc = ProgressSummary(state: state, now: now, calendar: calendar())
    let losAngeles = ProgressSummary(state: state, now: now, calendar: calendar(timeZone: "America/Los_Angeles"))
    #expect(utc.streak == 1)
    #expect(losAngeles.streak == 2)
    #expect(utc.weeklyMinutes == 30)
    #expect(losAngeles.weeklyMinutes == 20)
    #expect(utc.totalXP == losAngeles.totalXP)
}

@Test(arguments: [
    ("2026-03-09T17:00:00Z", ["2026-03-07T17:00:00Z", "2026-03-08T16:00:00Z", "2026-03-09T16:00:00Z"]),
    ("2026-11-02T18:00:00Z", ["2026-10-31T16:00:00Z", "2026-11-01T17:00:00Z", "2026-11-02T17:00:00Z"])
])
func streakUsesCalendarDaysAcrossDaylightSavingTransitions(now: String, timestamps: [String]) {
    let state = AppState(plan: plan, checkIns: timestamps.map { log($0, 15) })
    let summary = ProgressSummary(state: state, now: date(now), calendar: calendar(timeZone: "America/Los_Angeles"))
    #expect(summary.streak == 3)
    #expect(summary.weeklyMinutes == 15)
}

@Test func invalidNowDoesNotAdmitAnyActivity() {
    let state = AppState(plan: plan, checkIns: [log("2026-03-10T10:00:00Z", 15)])
    let summary = ProgressSummary(state: state, now: Date(timeIntervalSinceReferenceDate: .nan), calendar: calendar())
    #expect(summary.totalXP == 40)
    #expect(summary.weeklyMinutes == 0)
    #expect(summary.streak == 0)
}

@Test func streakSurvivesDaylightSavingChangesAtMidnight() {
    // Santiago's September transition skips midnight; that local day starts at 01:00.
    let state = AppState(plan: plan, checkIns: [
        log("2026-09-05T16:00:00Z", 15),
        log("2026-09-06T16:00:00Z", 15),
        log("2026-09-07T16:00:00Z", 15)
    ])
    let summary = ProgressSummary(
        state: state, now: date("2026-09-07T18:00:00Z"), calendar: calendar(timeZone: "America/Santiago")
    )
    #expect(summary.streak == 3)
    #expect(summary.weeklyMinutes == 15)
}
