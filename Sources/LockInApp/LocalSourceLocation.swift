import Foundation
import Darwin

/// App-owned write targets must never also be imported source files. In addition
/// to normalized paths, compare filesystem identities for case variants/hard links.
enum LocalSourceLocation {
    static func validate(_ source: URL, excluding reserved: [URL]) throws {
        guard source.isFileURL else { throw LocalSourceError.unreadable }
        let canonicalSource = try canonical(source)
        for target in reserved {
            let canonicalTarget = try canonical(target, mayBeMissing: true)
            if sameFile(canonicalSource, canonicalTarget) { throw LocalSourceError.reservedLocation }
            for candidate in [source.standardizedFileURL, canonicalSource] {
                let parent = candidate.deletingLastPathComponent().resolvingSymlinksInPath()
                let writeParent = target.deletingLastPathComponent().standardizedFileURL.resolvingSymlinksInPath()
                guard sameFile(parent, writeParent) || sameFile(parent, canonicalTarget.deletingLastPathComponent()) else { continue }
                // Include unique backup/rollback names and connection temp files.
                // Normal plans beside app storage remain readable.
                let name = candidate.lastPathComponent.lowercased()
                let targetName = target.lastPathComponent.lowercased()
                if name.hasPrefix(targetName + ".") && name.hasSuffix(".backup") ||
                    name.hasPrefix(".source-") && name.hasSuffix(".tmp") {
                    throw LocalSourceError.reservedLocation
                }
            }
        }
    }

    private static func canonical(_ url: URL, mayBeMissing: Bool = false) throws -> URL {
        var resolved = url.standardizedFileURL.resolvingSymlinksInPath()
        #if os(macOS)
        do {
            if try resolved.resourceValues(forKeys: [.isAliasFileKey]).isAliasFile == true {
                resolved = try URL(resolvingAliasFileAt: resolved, options: [.withoutUI, .withoutMounting])
                    .standardizedFileURL.resolvingSymlinksInPath()
            }
        } catch {
            if !mayBeMissing { throw LocalSourceAccess.sanitized(error) }
        }
        #endif
        return resolved
    }

    private static func sameFile(_ left: URL, _ right: URL) -> Bool {
        if left.standardizedFileURL.path == right.standardizedFileURL.path { return true }
        guard let leftID = identity(left), let rightID = identity(right) else { return false }
        return leftID.device == rightID.device && leftID.inode == rightID.inode
    }

    private static func identity(_ url: URL) -> (device: dev_t, inode: ino_t)? {
        var info = stat()
        let result = url.withUnsafeFileSystemRepresentation { path in
            path.map { stat($0, &info) } ?? -1
        }
        guard result == 0 else { return nil }
        return (info.st_dev, info.st_ino)
    }
}
