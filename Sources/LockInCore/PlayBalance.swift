import Foundation

public enum PlayBalanceError: Error, LocalizedError, Sendable {
    case invalidState, invalidDate, invalidAllowance, weeklyChangeUsed, recoveryRequired
    public var errorDescription: String? {
        switch self {
        case .invalidState: "The saved play balance contains invalid values."
        case .invalidDate: "The timer needs a valid clock and work interval."
        case .invalidAllowance: "Choose a 3, 4, or 5 hour play allowance."
        case .weeklyChangeUsed: "The allowance can change once per local Monday-to-Sunday week."
        case .recoveryRequired: "Log three new hours of productive work to earn the next play window."
        }
    }
}

public struct WorkInterval: Codable, Equatable, Sendable {
    public var start: Date
    public var end: Date
    public init(start: Date, end: Date) { self.start = start; self.end = end }
}

/// Manual accountability, not game detection or an operating-system blocker.
public struct PlayBalance: Codable, Equatable, Sendable {
    public static let recoverySeconds: TimeInterval = 3 * 60 * 60
    public static let allowedMinutes = [180, 240, 300]
    public private(set) var allowanceMinutes = 180
    public private(set) var pendingAllowanceMinutes: Int?
    public private(set) var lastAllowanceChange: Date?
    public private(set) var playedSeconds: TimeInterval = 0
    public private(set) var startedAt: Date?
    public private(set) var cycleStartedAt: Date?
    public private(set) var recoveryStartedAt: Date?
    public private(set) var creditedIntervals: [WorkInterval] = []
    public private(set) var lastRecoveredAt: Date?

    public init() {}
    public var isPlaying: Bool { startedAt != nil }
    public var isLocked: Bool { recoveryStartedAt != nil }
    public var creditedSeconds: TimeInterval { creditedIntervals.reduce(0) { $0 + $1.end.timeIntervalSince($1.start) } }
    public var remainingPlaySeconds: TimeInterval { max(0, Double(allowanceMinutes) * 60 - playedSeconds) }
    public var remainingRecoverySeconds: TimeInterval { max(0, Self.recoverySeconds - creditedSeconds) }

    /// A nonmutating display projection; ticking does not rewrite app storage.
    public func snapshot(at date: Date) -> Self {
        var snapshot = self
        try? snapshot.settle(at: date)
        if let start = snapshot.startedAt, date.timeIntervalSinceReferenceDate.isFinite {
            snapshot.playedSeconds += max(0, date.timeIntervalSince(start))
            snapshot.startedAt = date
        }
        return snapshot
    }

    public mutating func start(at date: Date) throws {
        try settle(at: date)
        guard !isLocked else { throw PlayBalanceError.recoveryRequired }
        if startedAt == nil {
            startedAt = date
            if cycleStartedAt == nil { cycleStartedAt = date }
        }
    }

    public mutating func pause(at date: Date) throws {
        try settle(at: date)
        if let start = startedAt {
            if cycleStartedAt == nil { cycleStartedAt = start }
            playedSeconds = min(Double(allowanceMinutes) * 60, playedSeconds + max(0, date.timeIntervalSince(start)))
            startedAt = nil
        }
    }

    public func mayChangeAllowance(at date: Date, calendar: Calendar) -> Bool {
        guard date.timeIntervalSinceReferenceDate.isFinite else { return false }
        guard let last = lastAllowanceChange else { return true }
        var weeks = calendar
        weeks.firstWeekday = 2
        weeks.minimumDaysInFirstWeek = 4
        guard date >= last, let interval = weeks.dateInterval(of: .weekOfYear, for: date) else { return false }
        return !interval.contains(last)
    }

    public mutating func changeAllowance(to minutes: Int, at date: Date, calendar: Calendar) throws {
        guard Self.allowedMinutes.contains(minutes) else { throw PlayBalanceError.invalidAllowance }
        try settle(at: date)
        if minutes == (pendingAllowanceMinutes ?? allowanceMinutes) { return }
        guard mayChangeAllowance(at: date, calendar: calendar) else { throw PlayBalanceError.weeklyChangeUsed }
        lastAllowanceChange = date
        if cycleStartedAt == nil, playedSeconds == 0, startedAt == nil, !isLocked { allowanceMinutes = minutes }
        else { pendingAllowanceMinutes = minutes }
    }

    /// Only new work inside the current recovery window qualifies; overlaps count once.
    /// Returns true only when this credit earns a new play cycle.
    @discardableResult
    public mutating func creditWork(from start: Date, to end: Date, now: Date) throws -> Bool {
        guard start.timeIntervalSinceReferenceDate.isFinite, end.timeIntervalSinceReferenceDate.isFinite,
              end >= start, end <= now else { throw PlayBalanceError.invalidDate }
        try settle(at: now)
        guard let lockDate = recoveryStartedAt else { return false }
        let clipped = WorkInterval(start: max(start, lockDate), end: end)
        guard clipped.end > clipped.start else { return false }
        let sorted = (creditedIntervals + [clipped]).sorted { $0.start < $1.start }
        var merged: [WorkInterval] = []
        for interval in sorted {
            if let last = merged.last, interval.start <= last.end {
                merged[merged.count - 1].end = max(last.end, interval.end)
            } else { merged.append(interval) }
        }
        creditedIntervals = merged
        guard creditedSeconds >= Self.recoverySeconds else { return false }
        allowanceMinutes = pendingAllowanceMinutes ?? allowanceMinutes
        pendingAllowanceMinutes = nil
        playedSeconds = 0
        startedAt = nil
        cycleStartedAt = nil
        recoveryStartedAt = nil
        creditedIntervals = []
        lastRecoveredAt = now
        return true
    }

    /// Settle an elapsed timer at the exact allowance boundary, even after sleep/relaunch.
    public mutating func settle(at date: Date) throws {
        guard date.timeIntervalSinceReferenceDate.isFinite else { throw PlayBalanceError.invalidDate }
        guard let start = startedAt else { return }
        let remaining = remainingPlaySeconds
        if date.timeIntervalSince(start) >= remaining {
            playedSeconds = Double(allowanceMinutes) * 60
            recoveryStartedAt = start.addingTimeInterval(remaining)
            startedAt = nil
        }
    }

    public func validate() throws {
        guard Self.allowedMinutes.contains(allowanceMinutes),
              pendingAllowanceMinutes.map({ Self.allowedMinutes.contains($0) }) ?? true,
              playedSeconds.isFinite, playedSeconds >= 0, playedSeconds <= Double(allowanceMinutes) * 60,
              [startedAt, cycleStartedAt, recoveryStartedAt, lastAllowanceChange, lastRecoveredAt].allSatisfy({ $0.map { $0.timeIntervalSinceReferenceDate.isFinite } ?? true }),
              !(isPlaying && isLocked),
              (isLocked && playedSeconds == Double(allowanceMinutes) * 60) || (!isLocked && playedSeconds < Double(allowanceMinutes) * 60),
              isLocked || creditedIntervals.isEmpty else { throw PlayBalanceError.invalidState }
        var previousEnd: Date?
        var total: TimeInterval = 0
        for interval in creditedIntervals {
            guard let lock = recoveryStartedAt,
                  interval.start.timeIntervalSinceReferenceDate.isFinite, interval.end.timeIntervalSinceReferenceDate.isFinite,
                  interval.start >= lock, interval.end > interval.start,
                  previousEnd.map({ interval.start > $0 }) ?? true else { throw PlayBalanceError.invalidState }
            total += interval.end.timeIntervalSince(interval.start)
            previousEnd = interval.end
        }
        guard total.isFinite, total < Self.recoverySeconds else { throw PlayBalanceError.invalidState }
    }
}
