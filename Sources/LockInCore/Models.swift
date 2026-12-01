import Foundation

public enum Track: String, Codable, CaseIterable, Identifiable, Sendable {
    case agentic, security, sysdesign, go, career
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .agentic: "Agentic AI"
        case .security: "Security"
        case .sysdesign: "System Design"
        case .go: "Go & Open Source"
        case .career: "Career"
        }
    }
    public var symbol: String {
        switch self {
        case .agentic: "sparkles"
        case .security: "lock.shield"
        case .sysdesign: "square.stack.3d.up"
        case .go: "terminal"
        case .career: "briefcase"
        }
    }
}

public struct PlanTask: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var track: Track
    public var week: Int
    public var sourceCompleted: Bool
    public init(id: String, title: String, track: Track, week: Int, sourceCompleted: Bool = false) {
        self.id = id; self.title = title; self.track = track; self.week = week
        self.sourceCompleted = sourceCompleted
    }
}

public struct StudyPlan: Codable, Equatable, Sendable {
    public var title: String
    public var tasks: [PlanTask]
    public init(title: String, tasks: [PlanTask]) { self.title = title; self.tasks = tasks }
    public var weeks: [Int] { Array(Set(tasks.map(\.week))).sorted() }
}

public struct CheckIn: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var taskID: String?
    public var track: Track
    public var date: Date
    public var minutes: Int
    public var note: String
    public init(id: UUID = UUID(), taskID: String? = nil, track: Track, date: Date = .now, minutes: Int, note: String = "") {
        self.id = id; self.taskID = taskID; self.track = track; self.date = date
        self.minutes = minutes; self.note = note
    }
}

public struct AppState: Codable, Equatable, Sendable {
    public var schemaVersion: Int = 1
    public var plan: StudyPlan
    public var selectedWeek: Int
    public var completedTaskIDs: Set<String>
    public var checkIns: [CheckIn]
    public var weeklyGoalMinutes: Int
    public var playBalance: PlayBalance?
    public var opportunities: [CareerOpportunity]?
    public init(plan: StudyPlan, selectedWeek: Int = 1, completedTaskIDs: Set<String> = [], checkIns: [CheckIn] = [], weeklyGoalMinutes: Int = 600, playBalance: PlayBalance? = nil, opportunities: [CareerOpportunity]? = nil) {
        self.plan = plan; self.selectedWeek = selectedWeek; self.completedTaskIDs = completedTaskIDs
        self.checkIns = checkIns; self.weeklyGoalMinutes = weeklyGoalMinutes
        self.playBalance = playBalance
        self.opportunities = opportunities
    }
}
