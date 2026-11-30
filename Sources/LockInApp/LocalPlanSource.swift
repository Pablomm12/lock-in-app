import Foundation
import LockInCore

/// Messages deliberately exclude underlying NSError text, URLs and bookmark bytes.
enum LocalSourceError: Error, Equatable, LocalizedError {
    case unavailable, stale, denied, missing, unreadable, invalidUTF8, oversized, noTasks
    case invalidConfiguration, unsupportedConfiguration, configurationWriteFailed
    case reservedLocation

    var errorDescription: String? {
        switch self {
        case .unavailable: "Persistent source connections are available on macOS. Import a file or paste a snapshot on this device."
        case .stale: "The saved connection is out of date. Reselect the Markdown file to renew read-only access."
        case .denied: "Read access was not granted or has been revoked. Reselect the Markdown file to grant read-only access."
        case .missing: "The connected file could not be found. Restore it or reselect the Markdown file."
        case .unreadable: "The source could not be read. Check file access, then retry or reselect the Markdown file."
        case .invalidUTF8: "This file is not UTF-8 Markdown. Save a UTF-8 copy and reselect it."
        case .oversized: "Keep the Markdown plan at or below 2 MB. Choose a smaller file."
        case .noTasks: "No supported tasks were found. Use a ### W1 heading and tagged checkboxes. Your current plan is kept."
        case .invalidConfiguration: "The private source connection could not be read. Reselect the file or disconnect to remove the saved connection."
        case .unsupportedConfiguration: "This source connection was saved by an unsupported version. Reselect the file or disconnect to replace it explicitly."
        case .configurationWriteFailed: "The private source connection could not be saved. Check local storage access and try again. Your current plan is kept."
        case .reservedLocation: "This file is in use by Lock In for local storage. Choose a separate Markdown plan outside the app's data, backup and temporary files. Your source and current plan are kept."
        }
    }
}

/// Private capability data; never put this record in AppState, exports or diagnostics.
struct LocalSourceRecord: Codable, Equatable {
    var schemaVersion = 1
    let bookmark: Data

    func validate() throws {
        guard schemaVersion == 1 else { throw LocalSourceError.unsupportedConfiguration }
        guard !bookmark.isEmpty, bookmark.count <= 256_000 else { throw LocalSourceError.invalidConfiguration }
    }
}

struct ResolvedLocalSource {
    let url: URL
    let isStale: Bool
}

/// Synchronous boundaries are injected for permission/failure tests; callers serialize access.
/// The adapter has no source-writing operation. Native reads are bounded before parsing.
struct LocalSourceAccess {
    var makeBookmark: (URL) throws -> Data
    var resolve: (Data) throws -> ResolvedLocalSource
    var startAccess: (URL) -> Bool
    var stopAccess: (URL) -> Void
    var read: (URL) throws -> Data

    static var native: LocalSourceAccess { LocalSourceAccess(
        makeBookmark: { url in
            #if os(macOS)
            return try url.bookmarkData(options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess], includingResourceValuesForKeys: nil, relativeTo: nil)
            #else
            throw LocalSourceError.unavailable
            #endif
        },
        resolve: { data in
            #if os(macOS)
            var stale = false
            let url = try URL(resolvingBookmarkData: data, options: [.withSecurityScope, .withoutUI], relativeTo: nil, bookmarkDataIsStale: &stale)
            return ResolvedLocalSource(url: url, isStale: stale)
            #else
            throw LocalSourceError.unavailable
            #endif
        },
        startAccess: { $0.startAccessingSecurityScopedResource() },
        stopAccess: { $0.stopAccessingSecurityScopedResource() },
        read: readSnapshot
    ) }

    static func readSnapshot(_ url: URL) throws -> Data {
        guard url.isFileURL else { throw LocalSourceError.unreadable }
        do {
            // Inspect the target type while opening the original scoped URL.
            // FileHandle follows symlinks; a safe symlink must not be rejected
            // merely because its own resource type is not a regular file.
            guard try url.resolvingSymlinksInPath().resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
                throw LocalSourceError.unreadable
            }
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            let bytes = try handle.read(upToCount: 2_000_001) ?? Data()
            guard bytes.count <= 2_000_000 else { throw LocalSourceError.oversized }
            return bytes
        } catch { throw sanitized(error) }
    }

    static func sanitized(_ error: Error) -> LocalSourceError {
        if let error = error as? LocalSourceError { return error }
        let value = error as NSError
        if value.domain == NSCocoaErrorDomain {
            if [NSFileReadNoSuchFileError, NSFileNoSuchFileError].contains(value.code) { return .missing }
            if value.code == NSFileReadNoPermissionError { return .denied }
        }
        if value.domain == NSPOSIXErrorDomain {
            if value.code == Int(POSIXErrorCode.ENOENT.rawValue) { return .missing }
            if [POSIXErrorCode.EACCES, .EPERM].contains(where: { value.code == Int($0.rawValue) }) { return .denied }
        }
        return .unreadable
    }
}

struct LocalPlanSource {
    var access = LocalSourceAccess.native
    var reservedURLs: [URL] = []

    func connect(to url: URL) throws -> (LocalSourceRecord, StudyPlan) {
        try withAccess(to: url) {
            let plan = try parse(access.read(url))
            let record = LocalSourceRecord(bookmark: try access.makeBookmark(url))
            try record.validate()
            return (record, plan)
        }
    }

    func refresh(_ record: LocalSourceRecord) throws -> StudyPlan {
        let resolved = try resolve(record)
        return try withAccess(to: resolved) { try parse(access.read(resolved)) }
    }

    /// Re-resolve and check the current location while applying. No content is
    /// re-read: only the reviewed snapshot is applied. Keep access balanced even
    /// when the config/state write fails, and retain no URL in persisted state.
    func withValidatedConnection<T>(_ record: LocalSourceRecord, selectedURL: URL?, apply: () throws -> T) throws -> T {
        let resolved = try resolve(record)
        return try withAccess(to: resolved) {
            if let selectedURL { try LocalSourceLocation.validate(selectedURL, excluding: reservedURLs) }
            return try apply()
        }
    }

    private func resolve(_ record: LocalSourceRecord) throws -> URL {
        try record.validate()
        let resolved: ResolvedLocalSource
        do { resolved = try access.resolve(record.bookmark) }
        catch {
            // A missing target can fail during resolution before scoped reading.
            throw LocalSourceAccess.sanitized(error) == .missing ? LocalSourceError.missing : .denied
        }
        guard !resolved.isStale else { throw LocalSourceError.stale }
        return resolved.url
    }

    private func withAccess<T>(to url: URL, _ read: () throws -> T) throws -> T {
        guard url.isFileURL else { throw LocalSourceError.unreadable }
        guard access.startAccess(url) else { throw LocalSourceError.denied }
        defer { access.stopAccess(url) }
        do {
            try LocalSourceLocation.validate(url, excluding: reservedURLs)
            return try read()
        }
        catch { throw LocalSourceAccess.sanitized(error) }
    }

    private func parse(_ data: Data) throws -> StudyPlan {
        guard data.count <= 2_000_000 else { throw LocalSourceError.oversized }
        guard let markdown = String(data: data, encoding: .utf8) else { throw LocalSourceError.invalidUTF8 }
        let plan = PlanParser.parse(markdown)
        guard !plan.tasks.isEmpty else { throw LocalSourceError.noTasks }
        return plan
    }
}

struct PlanSourceChanges {
    let added: [PlanTask]
    let removed: [PlanTask]
    let completionChanged: [PlanTask]

    init(from old: StudyPlan, to new: StudyPlan) {
        let oldByID = Dictionary(old.tasks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let newIDs = Set(new.tasks.map(\.id))
        added = new.tasks.filter { oldByID[$0.id] == nil }
        removed = old.tasks.filter { !newIDs.contains($0.id) }
        completionChanged = new.tasks.filter { task in
            oldByID[task.id].map { $0.sourceCompleted != task.sourceCompleted } ?? false
        }
    }
}

struct LocalPlanPreview: Identifiable {
    let id = UUID()
    let previousPlan: StudyPlan
    let plan: StudyPlan
    let connection: LocalSourceRecord
    let isNewConnection: Bool
    let changes: PlanSourceChanges
    // Selection URL is an in-memory safety check only, never persisted/exported.
    let selectedURL: URL?

    init(previousPlan: StudyPlan, plan: StudyPlan, connection: LocalSourceRecord, isNewConnection: Bool, selectedURL: URL? = nil) {
        self.previousPlan = previousPlan
        self.plan = plan
        self.connection = connection
        self.isNewConnection = isNewConnection
        changes = PlanSourceChanges(from: previousPlan, to: plan)
        self.selectedURL = selectedURL
    }
}
