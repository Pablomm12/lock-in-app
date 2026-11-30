import Foundation

public enum StateStoreError: Error, Equatable, Sendable, LocalizedError {
    case unreadable
    case corrupt
    case unsupportedSchemaVersion(Int)
    case invalidState(String)
    case writeFailed

    public var errorDescription: String? {
        switch self {
        case .unreadable:
            "The saved state could not be read. Check access to the storage location."
        case .corrupt:
            "The saved state is not valid Lock In JSON. Preserve the file before recovering it."
        case let .unsupportedSchemaVersion(version):
            "State schema \(version) is not supported by this version of Lock In."
        case let .invalidState(reason):
            "The state contains invalid values: \(reason)"
        case .writeFailed:
            "The state could not be saved. Check access and available disk space."
        }
    }
}

/// A synchronous, single-writer store. Callers serialize access to the same URL.
public struct StateStore: Sendable {
    private static let schemaVersion = 1
    private let url: URL

    public init(url: URL) {
        self.url = url
    }

    public static var defaultURL: URL {
        URL.applicationSupportDirectory
            .appendingPathComponent("LockIn", isDirectory: true)
            .appendingPathComponent("state.json")
    }

    /// Returns nil only when no file exists; all other failures are explicit.
    public func load() throws -> AppState? {
        guard url.isFileURL else { throw StateStoreError.unreadable }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            let error = error as NSError
            if error.domain == NSCocoaErrorDomain,
               error.code == NSFileReadNoSuchFileError,
               // A broken symbolic link is still an existing storage entry.
               (try? FileManager.default.destinationOfSymbolicLink(atPath: url.path)) == nil {
                return nil
            }
            throw StateStoreError.unreadable
        }

        return try Self.decode(data)
    }

    /// Decodes a complete exported state with the same schema and semantic checks as load().
    /// Callers accepting external data are responsible for bounding its size first.
    public static func decode(_ data: Data) throws -> AppState {
        struct Header: Decodable { let schemaVersion: Int }
        let decoder = JSONDecoder()
        let version: Int
        do {
            version = try decoder.decode(Header.self, from: data).schemaVersion
        } catch {
            throw StateStoreError.corrupt
        }
        guard version == Self.schemaVersion else {
            throw StateStoreError.unsupportedSchemaVersion(version)
        }

        let state: AppState
        do {
            state = try decoder.decode(AppState.self, from: data)
        } catch {
            throw StateStoreError.corrupt
        }
        try validate(state)
        return state
    }

    /// Existing unreadable, invalid, or unsupported files must be recovered explicitly.
    public func save(_ state: AppState) throws {
        try Self.validate(state)
        _ = try load()

        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(state)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try data.write(to: url, options: .atomic)
        } catch {
            throw StateStoreError.writeFailed
        }
    }

    public static func validate(_ state: AppState) throws {
        do { try OpportunityPipeline.validate(state.opportunities ?? []) }
        catch { throw StateStoreError.invalidState("The career opportunities are invalid. \(error.localizedDescription)") }
        do { try state.playBalance?.validate() }
        catch { throw StateStoreError.invalidState("The play balance is invalid.") }
        guard state.schemaVersion == Self.schemaVersion else {
            throw StateStoreError.unsupportedSchemaVersion(state.schemaVersion)
        }
        guard state.selectedWeek > 0 else {
            throw StateStoreError.invalidState("The selected week must be positive.")
        }
        guard state.weeklyGoalMinutes >= 0 else {
            throw StateStoreError.invalidState("The weekly goal cannot be negative.")
        }

        var taskIDs = Set<String>()
        for task in state.plan.tasks {
            guard !task.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  !task.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  task.week > 0 else {
                throw StateStoreError.invalidState("Tasks need a nonempty ID, title, and positive week.")
            }
            guard taskIDs.insert(task.id).inserted else {
                throw StateStoreError.invalidState("Task IDs must be unique.")
            }
        }
        guard state.completedTaskIDs.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
            throw StateStoreError.invalidState("Completed task IDs cannot be empty.")
        }

        var checkInIDs = Set<UUID>()
        var totalMinutes = 0
        for checkIn in state.checkIns {
            guard checkIn.minutes >= 0,
                  checkIn.date.timeIntervalSinceReferenceDate.isFinite,
                  checkIn.taskID.map({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) ?? true else {
                throw StateStoreError.invalidState("Check-ins need nonnegative minutes, a finite date, and a nonempty task ID when provided.")
            }
            guard checkInIDs.insert(checkIn.id).inserted else {
                throw StateStoreError.invalidState("Check-in IDs must be unique.")
            }
            let (sum, overflow) = totalMinutes.addingReportingOverflow(checkIn.minutes)
            guard !overflow else {
                throw StateStoreError.invalidState("Total check-in minutes exceed the supported range.")
            }
            totalMinutes = sum
        }
    }
}
