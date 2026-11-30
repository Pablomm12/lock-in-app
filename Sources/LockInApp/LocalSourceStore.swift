import Foundation
import Darwin

/// A separate, versioned private config. Only explicit connect/reselect replaces it.
/// The app's serialized source actions are its single writer.
struct LocalSourceStore {
    let url: URL

    func load() throws -> LocalSourceRecord? {
        guard url.isFileURL else { throw LocalSourceError.invalidConfiguration }
        do {
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            let data = try handle.read(upToCount: 400_001) ?? Data()
            guard data.count <= 400_000 else { throw LocalSourceError.invalidConfiguration }
            let record = try JSONDecoder().decode(LocalSourceRecord.self, from: data)
            try record.validate()
            return record
        } catch {
            let value = error as NSError
            if value.domain == NSCocoaErrorDomain, [NSFileReadNoSuchFileError, NSFileNoSuchFileError].contains(value.code),
               (try? FileManager.default.destinationOfSymbolicLink(atPath: url.path)) == nil { return nil }
            if let error = error as? LocalSourceError { throw error }
            throw LocalSourceError.invalidConfiguration
        }
    }

    /// Replacing an invalid/unsupported connection is an explicit user action.
    /// Atomic replacement also replaces a symlink itself rather than its target.
    func replace(with record: LocalSourceRecord) throws {
        try record.validate()
        guard url.isFileURL else { throw LocalSourceError.configurationWriteFailed }
        do {
            let manager = FileManager.default
            try manager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let bytes = try JSONEncoder().encode(record)
            let temporary = url.deletingLastPathComponent().appendingPathComponent(".source-\(UUID().uuidString).tmp")
            guard manager.createFile(atPath: temporary.path, contents: nil, attributes: [.posixPermissions: 0o600]) else {
                throw LocalSourceError.configurationWriteFailed
            }
            defer { try? manager.removeItem(at: temporary) }
            // Set permissions before any capability bytes, then atomically rename
            // within this directory. A permission failure cannot replace old config.
            try manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: temporary.path)
            let handle = try FileHandle(forWritingTo: temporary)
            defer { try? handle.close() }
            try handle.write(contentsOf: bytes)
            try handle.synchronize()
            try handle.close()
            guard rename(temporary.path, url.path) == 0 else { throw LocalSourceError.configurationWriteFailed }
        } catch { throw LocalSourceError.configurationWriteFailed }
    }

    /// Explicit disconnect also removes an unreadable/unsupported connection.
    func disconnect() throws {
        guard url.isFileURL else { throw LocalSourceError.configurationWriteFailed }
        do {
            // A malformed config location must never become a recursive deletion.
            if let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
               attributes[.type] as? FileAttributeType == .typeDirectory {
                throw LocalSourceError.configurationWriteFailed
            }
            try FileManager.default.removeItem(at: url)
        }
        catch {
            let value = error as NSError
            if value.domain == NSCocoaErrorDomain, value.code == NSFileNoSuchFileError { return }
            throw LocalSourceError.configurationWriteFailed
        }
    }
}
