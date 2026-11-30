import Foundation

/// A pure snapshot of completion and logged activity, using the caller's clock and calendar.
public struct ProgressSummary: Equatable, Sendable {
    public let totalXP: Int
    public let streak: Int
    public let weeklyMinutes: Int
    public let completedCount: Int
    public let trackProgress: [Track: Double]

    public init(state: AppState, now: Date = .now, calendar: Calendar = .current) {
        var knownIDs: Set<String> = []
        let tasks = state.plan.tasks.filter { knownIDs.insert($0.id).inserted }
        let completed = state.completedTaskIDs.union(state.plan.tasks.filter(\.sourceCompleted).map(\.id))
            .intersection(knownIDs)
        completedCount = completed.count
        trackProgress = Dictionary(uniqueKeysWithValues: Track.allCases.map { track in
            let selected = tasks.filter { $0.week == state.selectedWeek && $0.track == track }
            let count = selected.filter { completed.contains($0.id) }.count
            return (track, selected.isEmpty ? 0 : Double(count) / Double(selected.count))
        })

        var seenLogs: Set<UUID> = []
        let logs = state.checkIns.filter {
            (1...1_440).contains($0.minutes) && $0.date.timeIntervalSinceReferenceDate.isFinite &&
                now.timeIntervalSinceReferenceDate.isFinite && $0.date <= now &&
                calendar.dateInterval(of: .day, for: $0.date) != nil && seenLogs.insert($0.id).inserted
        }
        let loggedMinutes = logs.reduce(0) { Self.addClamping($0, $1.minutes) }
        let completionXP = completedCount.multipliedReportingOverflow(by: 20)
        totalXP = Self.addClamping(completionXP.overflow ? Int.max : completionXP.partialValue, loggedMinutes)

        if now.timeIntervalSinceReferenceDate.isFinite,
           let week = calendar.dateInterval(of: .weekOfYear, for: now) {
            weeklyMinutes = logs.filter { $0.date >= week.start && $0.date < week.end }
                .reduce(0) { Self.addClamping($0, $1.minutes) }
        } else {
            weeklyMinutes = 0
        }

        let days = Set(logs.map { calendar.startOfDay(for: $0.date) })
        var count = 0
        if now.timeIntervalSinceReferenceDate.isFinite,
           let today = calendar.dateInterval(of: .day, for: now)?.start {
            var day: Date? = days.contains(today) ? today : Self.previousDay(before: today, calendar: calendar)
            while let current = day, days.contains(current) {
                count += 1
                day = Self.previousDay(before: current, calendar: calendar)
            }
        }
        streak = count
    }

    private static func previousDay(before day: Date, calendar: Calendar) -> Date? {
        // A skipped midnight can move arithmetic to 01:00; normalize each predecessor again.
        calendar.date(byAdding: .day, value: -1, to: day).map { calendar.startOfDay(for: $0) }
    }

    private static func addClamping(_ lhs: Int, _ rhs: Int) -> Int {
        let sum = lhs.addingReportingOverflow(rhs)
        return sum.overflow ? Int.max : sum.partialValue
    }
}
