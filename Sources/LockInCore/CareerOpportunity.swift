import Foundation

public enum OpportunityStage: String, Codable, CaseIterable, Identifiable, Sendable {
    case saved, preparing, applied, interview, closed
    public var id: String { rawValue }
    public var title: String { rawValue.capitalized }
}

public struct OpportunityEvidence: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var url: URL
    public init(id: UUID = UUID(), title: String, url: URL) {
        self.id = id; self.title = title; self.url = url
    }
}

/// User-authored local records. Dates describe plans, never eligibility or rewards.
public struct CareerOpportunity: Identifiable, Codable, Equatable, Sendable {
    public var schemaVersion = 1
    public var id: UUID
    public var company: String
    public var role: String
    public var stage: OpportunityStage
    public var roleURL: URL?
    public var nextAction: String
    public var nextActionDate: Date?
    public var notes: String
    public var evidence: [OpportunityEvidence]

    public init(id: UUID = UUID(), company: String, role: String, stage: OpportunityStage = .saved,
                roleURL: URL? = nil, nextAction: String = "", nextActionDate: Date? = nil,
                notes: String = "", evidence: [OpportunityEvidence] = []) {
        self.id = id; self.company = company; self.role = role; self.stage = stage
        self.roleURL = roleURL; self.nextAction = nextAction; self.nextActionDate = nextActionDate
        self.notes = notes; self.evidence = evidence
    }

    public func validate() throws {
        guard schemaVersion == 1 else { throw OpportunityError.invalid("This opportunity version is not supported.") }
        try OpportunityPipeline.validateText(company, name: "Company", limit: 120, required: true)
        try OpportunityPipeline.validateText(role, name: "Role", limit: 160, required: true)
        try OpportunityPipeline.validateText(nextAction, name: "Next action", limit: 500)
        try OpportunityPipeline.validateText(notes, name: "Notes", limit: 10_000)
        if let nextActionDate {
            let seconds = nextActionDate.timeIntervalSince1970
            guard seconds.isFinite, (-62_135_596_800...253_402_300_799).contains(seconds) else {
                throw OpportunityError.invalid("Choose a valid next-action date.")
            }
        }
        if let roleURL { try OpportunityPipeline.validateURL(roleURL) }
        guard evidence.count <= 20, Set(evidence.map(\.id)).count == evidence.count else {
            throw OpportunityError.invalid("Use up to 20 evidence links with unique identities.")
        }
        for link in evidence {
            try OpportunityPipeline.validateText(link.title, name: "Evidence title", limit: 120, required: true)
            try OpportunityPipeline.validateURL(link.url)
        }
    }
}

public enum OpportunityError: Error, Equatable, LocalizedError, Sendable {
    case invalid(String)
    public var errorDescription: String? { switch self { case let .invalid(message): message } }
}

public enum OpportunityPipeline {
    public static func validate(_ records: [CareerOpportunity]) throws {
        guard records.count <= 1_000, Set(records.map(\.id)).count == records.count else {
            throw OpportunityError.invalid("Use up to 1,000 opportunities with unique identities.")
        }
        for record in records { try record.validate() }
    }

    static func validateText(_ text: String, name: String, limit: Int, required: Bool = false) throws {
        guard text.count <= limit,
              !required || !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              text.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) || $0 == "\n" || $0 == "\t" }) else {
            throw OpportunityError.invalid("\(name) \(required ? "is required and " : "")must be at most \(limit) characters, without unsupported control characters.")
        }
    }

    public static func validatedURL(_ text: String) throws -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        guard !trimmed.contains(where: { $0.isWhitespace }), !trimmed.contains("\\"),
              let url = URL(string: trimmed) else { throw unsafeLink }
        try validateURL(url)
        return url
    }

    public static func validateURL(_ url: URL) throws {
        let raw = url.absoluteString
        guard raw.utf8.count <= 2_048,
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let scheme = parts.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = parts.host, !host.isEmpty,
              !host.contains(where: { $0.isWhitespace || $0.isNewline }),
              !host.contains("\\"), !host.contains("@"),
              parts.user == nil, parts.password == nil,
              !raw.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }),
              !raw.contains("\\") else { throw unsafeLink }
    }

    private static var unsafeLink: OpportunityError {
        .invalid("Use an HTTP or HTTPS link with a host and no username or password.")
    }

    public static func matching(_ records: [CareerOpportunity], search: String = "", stage: OpportunityStage? = nil) -> [CareerOpportunity] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return records.filter {
            (stage == nil || $0.stage == stage) && (query.isEmpty ||
                [$0.company, $0.role, $0.nextAction, $0.notes].contains { $0.localizedStandardContains(query) })
        }.sorted {
            if $0.company != $1.company { return $0.company.localizedStandardCompare($1.company) == .orderedAscending }
            if $0.role != $1.role { return $0.role.localizedStandardCompare($1.role) == .orderedAscending }
            return $0.id.uuidString < $1.id.uuidString
        }
    }

    /// Today's actions first, then future dates, then earlier plans, then undated actions.
    /// Earlier plans remain available without overdue language or disabled controls.
    public static func nextActions(_ records: [CareerOpportunity], at date: Date, calendar: Calendar) -> [CareerOpportunity] {
        guard date.timeIntervalSinceReferenceDate.isFinite else { return [] }
        let today = calendar.startOfDay(for: date)
        func group(_ record: CareerOpportunity) -> Int {
            guard let planned = record.nextActionDate else { return 3 }
            if calendar.isDate(planned, inSameDayAs: date) { return 0 }
            return planned >= today ? 1 : 2
        }
        return records.filter { $0.stage != .closed && !$0.nextAction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.sorted {
            if group($0) != group($1) { return group($0) < group($1) }
            if $0.nextActionDate != $1.nextActionDate { return ($0.nextActionDate ?? .distantFuture) < ($1.nextActionDate ?? .distantFuture) }
            return $0.id.uuidString < $1.id.uuidString
        }
    }
}
