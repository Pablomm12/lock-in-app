import Foundation

public enum BackupRestoreError: Error, Equatable, Sendable, LocalizedError {
    case unreadableBackup, backupTooLarge
    case invalidBackup(StateStoreError)
    case existingStateUnavailable(StateStoreError), existingStateTooLarge
    case stalePreview, differentStore, invalidDate
    case rollbackFailed, replacementFailed, replacementUnverified

    public var errorDescription: String? {
        switch self {
        case .unreadableBackup: "The selected backup could not be read."
        case .backupTooLarge: "The backup exceeds the 16 MiB restore limit."
        case let .invalidBackup(error): "The backup cannot be restored. \(error.localizedDescription)"
        case let .existingStateUnavailable(error):
            "Local data must be readable and valid before restoring. Retry access or use explicit backed-up recovery separately. \(error.localizedDescription)"
        case .existingStateTooLarge:
            "Local data exceeds the 16 MiB restore limit. Preserve it and use explicit backed-up recovery separately."
        case .stalePreview: "Local data changed after this preview. Review a refreshed preview before replacing it."
        case .differentStore: "This preview belongs to a different store. Review a new preview."
        case .invalidDate: "Restore needs a valid clock."
        case .rollbackFailed: "The rollback copy could not be created and verified. Local data was not replaced."
        case .replacementFailed: "The replacement could not be saved. Any completed rollback copy has been retained."
        case .replacementUnverified:
            "The replacement could not be reloaded and verified. Pause changes and retry loading; any rollback copy has been retained."
        }
    }
}

/// Counts describe the effective replacement, including source-completed tasks once.
public struct BackupRestoreSummary: Equatable, Sendable {
    public let planTitle: String
    public let taskCount: Int
    public let completedTaskCount: Int
    /// Includes local completion IDs for tasks no longer in this plan.
    public let savedCompletionCount: Int
    public let logCount: Int
    public let loggedMinutes: Int
    public let weeks: [Int]
    public let selectedWeek: Int
    public let weeklyGoalMinutes: Int
    public let opportunityCount: Int

    fileprivate init(_ state: AppState) {
        planTitle = state.plan.title
        taskCount = state.plan.tasks.count
        completedTaskCount = state.plan.tasks.filter {
            $0.sourceCompleted || state.completedTaskIDs.contains($0.id)
        }.count
        savedCompletionCount = state.completedTaskIDs.count
        logCount = state.checkIns.count
        // StateStore validation has already checked the total for overflow.
        loggedMinutes = state.checkIns.reduce(0) { $0 + $1.minutes }
        weeks = state.plan.weeks
        selectedWeek = state.selectedWeek
        weeklyGoalMinutes = state.weeklyGoalMinutes
        opportunityCount = state.opportunities?.count ?? 0
    }
}

/// Only the engine can construct this immutable, validated replacement and equality token.
/// Discarding a preview cancels the operation without writing anything.
public struct BackupRestorePreview: Sendable {
    public let current: BackupRestoreSummary?
    public let replacement: BackupRestoreSummary
    public let retainsLocalPlayBalance: Bool
    public let retentionDescription: String
    fileprivate let storeURL: URL
    fileprivate let expectedBytes: Data?
    fileprivate let candidate: AppState
    fileprivate let candidateBytes: Data

    fileprivate init(storeURL: URL, expectedBytes: Data?, current: AppState?, candidate: AppState, candidateBytes: Data) {
        self.storeURL = storeURL
        self.expectedBytes = expectedBytes
        self.candidate = candidate
        self.candidateBytes = candidateBytes
        self.current = current.map(BackupRestoreSummary.init)
        replacement = BackupRestoreSummary(candidate)
        retainsLocalPlayBalance = current?.playBalance != nil
        let rollback = current == nil
            ? "No saved study state exists, so no rollback copy will be created."
            : "The current study file will be retained as a unique timestamped rollback copy before replacement."
        let play = retainsLocalPlayBalance
            ? "Your exact local play ledger, allowance settings, weekly change history and cycle will be kept. Imported logs earn no play recovery."
            : "The backup's valid play ledger, if present, will be restored without crediting imported logs."
        retentionDescription = "\(rollback) Career opportunities, including closed records, are replaced by the backup; an older backup without opportunities clears the pipeline. \(play) Focus timer data and the independent source connection will be kept."
    }
}

public struct BackupRestoreReceipt: Sendable {
    /// Reloaded from storage after the atomic replacement; publish only on success.
    public let state: AppState
    /// A filename only, never an absolute storage or source path. Nil for a previously absent state.
    public let rollbackFileName: String?
    public let appliedAt: Date
}

/// Synchronous single-writer operation. Serialize preview/apply with every other state writer.
/// This engine touches only the injected app-owned state file and new rollback copies beside it.
public struct BackupRestore: Sendable {
    /// JSON history is allowed more space than the separate 2 MB Markdown import limit.
    public static let maximumBackupBytes = 16 * 1_024 * 1_024
    private let storeURL: URL
    private let files: any BackupRestoreFileSystem

    public init(storeURL: URL = StateStore.defaultURL) {
        self.init(storeURL: storeURL, files: LocalBackupRestoreFileSystem())
    }

    init(storeURL: URL, files: any BackupRestoreFileSystem) {
        self.storeURL = storeURL.standardizedFileURL
        self.files = files
    }

    /// Bounds the selected file while reading; closes it before returning. Never writes.
    public func preview(fileURL: URL) throws -> BackupRestorePreview {
        let data: Data
        do {
            guard let read = try files.read(fileURL, maximumBytes: Self.maximumBackupBytes) else {
                throw BackupRestoreError.unreadableBackup
            }
            data = read
        } catch BackupRestoreFileError.tooLarge { throw BackupRestoreError.backupTooLarge }
        catch { throw BackupRestoreError.unreadableBackup }
        return try preview(data: data)
    }

    /// The Data API also enforces the limit before decoding. Never writes or retains the source URL.
    public func preview(data: Data) throws -> BackupRestorePreview {
        guard data.count <= Self.maximumBackupBytes else { throw BackupRestoreError.backupTooLarge }
        var candidate: AppState
        do { candidate = try StateStore.decode(data) }
        catch let error as StateStoreError { throw BackupRestoreError.invalidBackup(error) }
        let (bytes, current) = try currentSnapshot()
        if let play = current?.playBalance { candidate.playBalance = play }
        try StateStore.validate(candidate)
        let candidateBytes = try encodeCandidate(candidate)
        return BackupRestorePreview(
            storeURL: storeURL, expectedBytes: bytes, current: current, candidate: candidate, candidateBytes: candidateBytes
        )
    }

    /// Call only after explicit replacement confirmation and an app-level focus.hasStarted recheck.
    /// Date is injected for naming/receipt only; restore never settles or credits the play ledger.
    public func apply(_ preview: BackupRestorePreview, at date: Date) throws -> BackupRestoreReceipt {
        guard preview.storeURL == storeURL else { throw BackupRestoreError.differentStore }
        guard date.timeIntervalSinceReferenceDate.isFinite else { throw BackupRestoreError.invalidDate }
        let (original, current) = try currentSnapshot()
        guard original == preview.expectedBytes else { throw BackupRestoreError.stalePreview }
        try StateStore.validate(preview.candidate)
        if let play = current?.playBalance, preview.candidate.playBalance != play {
            throw BackupRestoreError.stalePreview
        }
        let replacement = preview.candidateBytes
        guard replacement.count <= Self.maximumBackupBytes else { throw BackupRestoreError.backupTooLarge }
        _ = try StateStore.decode(replacement)

        var rollbackURL: URL?
        if let original {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            let timestamp = formatter.string(from: date).replacingOccurrences(of: ":", with: "-")
            let copy = storeURL.deletingLastPathComponent().appendingPathComponent(
                "state.restore-\(timestamp)-\(UUID().uuidString).backup"
            )
            do {
                try files.writeRollback(original, to: copy)
                guard try files.read(copy, maximumBytes: Self.maximumBackupBytes) == original else {
                    throw BackupRestoreError.rollbackFailed
                }
            } catch { throw BackupRestoreError.rollbackFailed }
            rollbackURL = copy
        }
        // Catch a writer that changed state while the rollback copy was being made.
        // This check is not a cross-process compare-and-swap; callers must serialize writers.
        let (latest, _) = try currentSnapshot()
        guard latest == original else { throw BackupRestoreError.stalePreview }
        do { try files.replaceState(replacement, at: storeURL) }
        catch { throw BackupRestoreError.replacementFailed }
        do {
            let (bytes, state) = try currentSnapshot()
            guard bytes == replacement, let state, state == preview.candidate else {
                throw BackupRestoreError.replacementUnverified
            }
            return BackupRestoreReceipt(state: state, rollbackFileName: rollbackURL?.lastPathComponent, appliedAt: date)
        } catch { throw BackupRestoreError.replacementUnverified }
    }

    private func encodeCandidate(_ candidate: AppState) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let bytes: Data
        do { bytes = try encoder.encode(candidate) }
        catch { throw BackupRestoreError.replacementFailed }
        // Retaining local play data or reformatting can expand the imported JSON.
        guard bytes.count <= Self.maximumBackupBytes else { throw BackupRestoreError.backupTooLarge }
        return bytes
    }

    private func currentSnapshot() throws -> (Data?, AppState?) {
        let bytes: Data?
        do { bytes = try files.read(storeURL, maximumBytes: Self.maximumBackupBytes) }
        catch BackupRestoreFileError.tooLarge { throw BackupRestoreError.existingStateTooLarge }
        catch { throw BackupRestoreError.existingStateUnavailable(.unreadable) }
        guard let bytes else { return (nil, nil) }
        do { return (bytes, try StateStore.decode(bytes)) }
        catch let error as StateStoreError { throw BackupRestoreError.existingStateUnavailable(error) }
    }
}

// Internal seam exercises write/read faults without filesystem permissions that vary under root/CI.
protocol BackupRestoreFileSystem: Sendable {
    func read(_ url: URL, maximumBytes: Int) throws -> Data?
    func writeRollback(_ data: Data, to url: URL) throws
    func replaceState(_ data: Data, at url: URL) throws
}

enum BackupRestoreFileError: Error { case tooLarge, unreadable }

struct LocalBackupRestoreFileSystem: BackupRestoreFileSystem {
    func read(_ url: URL, maximumBytes: Int) throws -> Data? {
        guard url.isFileURL else { throw BackupRestoreFileError.unreadable }
        let attributes: [FileAttributeKey: Any]
        do { attributes = try FileManager.default.attributesOfItem(atPath: url.path) }
        catch {
            let cocoa = error as NSError
            if cocoa.domain == NSCocoaErrorDomain, cocoa.code == NSFileReadNoSuchFileError,
               (try? FileManager.default.destinationOfSymbolicLink(atPath: url.path)) == nil { return nil }
            throw BackupRestoreFileError.unreadable
        }
        // Refuse directories and links (including valid ones); copies must be independent regular files.
        guard attributes[.type] as? FileAttributeType == .typeRegular else { throw BackupRestoreFileError.unreadable }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var data = Data()
        while true {
            let chunk = try handle.read(upToCount: min(64 * 1_024, maximumBytes + 1 - data.count)) ?? Data()
            if chunk.isEmpty { return data }
            data.append(chunk)
            guard data.count <= maximumBytes else { throw BackupRestoreFileError.tooLarge }
        }
    }

    func writeRollback(_ data: Data, to url: URL) throws {
        // No copyItem: a symlink must never stand in for the original bytes. Never overwrite a copy.
        try data.write(to: url, options: .withoutOverwriting)
    }

    func replaceState(_ data: Data, at url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}
