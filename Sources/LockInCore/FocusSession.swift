import Foundation

/// A wall-clock countdown. Pauses retain fractional seconds; only explicit logging earns XP.
public struct FocusSession: Codable, Equatable, Sendable {
    private let durationMinutes: Int
    private var remainingTime: TimeInterval
    private var endDate: Date?

    public init(durationMinutes: Int = 25) {
        self.durationMinutes = min(max(0, durationMinutes), Int.max / 60)
        self.remainingTime = TimeInterval(self.durationMinutes * 60)
    }

    /// Whether a countdown is scheduled. Use isFinished(at:) to check its deadline.
    public var isRunning: Bool { endDate != nil }
    /// The scheduled boundary, retained until pause/reset. Used to record actual work segments.
    public var scheduledEndDate: Date? { endDate }

    /// Starts or resumes. A running or completed session requires reset before restarting.
    public mutating func start(at date: Date = .now) {
        guard endDate == nil, remainingTime > 0,
              date.timeIntervalSinceReferenceDate.isFinite else { return }
        let deadline = date.addingTimeInterval(remainingTime)
        guard deadline.timeIntervalSinceReferenceDate.isFinite, deadline > date else { return }
        endDate = deadline
    }

    public mutating func pause(at date: Date = .now) {
        guard endDate != nil, date.timeIntervalSinceReferenceDate.isFinite else { return }
        remainingTime = remainingInterval(at: date)
        endDate = nil
    }

    public mutating func reset() {
        remainingTime = TimeInterval(durationMinutes * 60)
        endDate = nil
    }

    /// Rounds upward so the display never reaches zero before the deadline.
    public func remainingSeconds(at date: Date = .now) -> Int {
        let seconds = remainingInterval(at: date).rounded(.up)
        let maximum = durationMinutes * 60
        // Double(Int.max) rounds above Int.max; check before converting to Int.
        return seconds >= Double(maximum) ? maximum : Int(seconds)
    }

    public func isFinished(at date: Date = .now) -> Bool {
        remainingInterval(at: date) == 0
    }

    /// Complete minutes only, bounded by the configured duration.
    public func elapsedMinutes(at date: Date = .now) -> Int {
        let elapsed = TimeInterval(durationMinutes * 60) - remainingInterval(at: date)
        let minutes = (elapsed / 60).rounded(.down)
        return minutes >= Double(durationMinutes) ? durationMinutes : Int(minutes)
    }

    private func remainingInterval(at date: Date) -> TimeInterval {
        guard let endDate, date.timeIntervalSinceReferenceDate.isFinite else {
            return remainingTime
        }
        // A backward clock adjustment cannot add more than the last resume's budget.
        return max(0, min(remainingTime, endDate.timeIntervalSince(date)))
    }

    private enum CodingKeys: String, CodingKey {
        case durationMinutes, remainingTime, endDate
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let duration = try values.decode(Int.self, forKey: .durationMinutes)
        let remaining = try values.decode(TimeInterval.self, forKey: .remainingTime)
        let deadline = try values.decodeIfPresent(Date.self, forKey: .endDate)
        guard (0...Int.max / 60).contains(duration),
              remaining.isFinite, remaining >= 0, remaining <= TimeInterval(duration * 60),
              deadline.map({ $0.timeIntervalSinceReferenceDate.isFinite && remaining > 0 }) ?? true else {
            throw DecodingError.dataCorrupted(.init(
                codingPath: decoder.codingPath,
                debugDescription: "Invalid focus duration, remaining time, or end date."
            ))
        }
        durationMinutes = duration
        remainingTime = remaining
        endDate = deadline
    }
}
