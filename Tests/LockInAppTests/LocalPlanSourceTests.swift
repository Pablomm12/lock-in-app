import Foundation
import Testing
import LockInCore
@testable import LockInApp

/// Synthetic capability provider; exercises boundaries without claiming signed sandbox access.
@MainActor
final class SourceTestAccess {
    let url: URL
    let bookmark = Data("synthetic-private-capability".utf8)
    var starts = 0
    var stops = 0
    var granted = true
    var stale = false
    var resolutionFails = false
    var resolutionError: Error?
    var resolvedURL: URL?
    var bookmarkFails = false
    var readError: Error?

    init(url: URL) { self.url = url }

    var adapter: LocalPlanSource {
        LocalPlanSource(access: LocalSourceAccess(
            makeBookmark: { _ in
                if self.bookmarkFails { throw CocoaError(.fileReadNoPermission) }
                return self.bookmark
            },
            resolve: { data in
                if let error = self.resolutionError { throw error }
                guard data == self.bookmark, !self.resolutionFails else { throw CocoaError(.fileReadCorruptFile) }
                return ResolvedLocalSource(url: self.resolvedURL ?? self.url, isStale: self.stale)
            },
            startAccess: { _ in self.starts += 1; return self.granted },
            stopAccess: { _ in self.stops += 1 },
            read: { url in
                if let error = self.readError { throw error }
                return try LocalSourceAccess.readSnapshot(url)
            }
        ))
    }
}

@MainActor
func withSourceFixture(_ body: (ModelTestFixture, SourceTestAccess) throws -> Void) throws {
    try withModelFixture { fixture in
        let access = SourceTestAccess(url: fixture.directory.appendingPathComponent("synthetic-plan.md"))
        try Data(sourceMarkdown.utf8).write(to: access.url)
        try body(fixture, access)
    }
}

let sourceMarkdown = """
# Synthetic practice
### W1
- [ ] #security Model a small service
- [x] #go Explore an interface
### W2
- [ ] #career Draft a short example
"""

@Suite @MainActor
struct LocalPlanSourceTests {
    @Test func connectAndRefreshReadOnlyWithBalancedAccess() throws {
        try withSourceFixture { _, access in
            let original = try Data(contentsOf: access.url)
            let modified = try access.url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            let (record, plan) = try access.adapter.connect(to: access.url)
            #expect(plan.tasks.count == 3)
            #expect(try access.adapter.refresh(record) == plan)
            #expect(access.starts == 2 && access.stops == 2)
            #expect(try Data(contentsOf: access.url) == original)
            #expect(try access.url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate == modified)
        }
    }

    @Test func deniedAccessDoesNotReadOrStopAnUnstartedScope() throws {
        try withSourceFixture { _, access in
            access.granted = false
            #expect(throws: LocalSourceError.denied) { try access.adapter.connect(to: access.url) }
            #expect(throws: LocalSourceError.denied) { try access.adapter.refresh(LocalSourceRecord(bookmark: access.bookmark)) }
            #expect(access.starts == 2 && access.stops == 0)
        }
    }

    @Test func revokedAndStaleBookmarksAreActionableWithoutReading() throws {
        try withSourceFixture { _, access in
            let record = LocalSourceRecord(bookmark: access.bookmark)
            access.resolutionFails = true
            #expect(throws: LocalSourceError.denied) { try access.adapter.refresh(record) }
            access.resolutionFails = false
            access.stale = true
            #expect(throws: LocalSourceError.stale) { try access.adapter.refresh(record) }
            access.stale = false
            access.resolutionError = CocoaError(.fileReadNoSuchFile)
            #expect(throws: LocalSourceError.missing) { try access.adapter.refresh(record) }
            #expect(access.starts == 0 && access.stops == 0)
        }
    }

    @Test func missingSourceStopsAccess() throws {
        try withSourceFixture { _, access in
            try FileManager.default.removeItem(at: access.url)
            #expect(throws: LocalSourceError.missing) { try access.adapter.connect(to: access.url) }
            #expect(access.starts == 1 && access.stops == 1)
        }
    }

    @Test func invalidUTF8AndNoTasksNeverProduceAPlan() throws {
        try withSourceFixture { _, access in
            try Data([0xff, 0xfe]).write(to: access.url)
            #expect(throws: LocalSourceError.invalidUTF8) { try access.adapter.connect(to: access.url) }
            try Data("# Empty\n### W1\nNo supported checkboxes".utf8).write(to: access.url)
            #expect(throws: LocalSourceError.noTasks) { try access.adapter.connect(to: access.url) }
            #expect(access.starts == 2 && access.stops == 2)
        }
    }

    @Test func twoMegabyteBoundaryIsEnforcedWithoutWritingSource() throws {
        try withSourceFixture { _, access in
            let prefix = Data(sourceMarkdown.utf8)
            var bytes = prefix
            bytes.append(Data(repeating: 32, count: 2_000_000 - prefix.count))
            try bytes.write(to: access.url)
            #expect(try LocalSourceAccess.readSnapshot(access.url).count == 2_000_000)
            bytes.append(32)
            try bytes.write(to: access.url)
            #expect(throws: LocalSourceError.oversized) { try access.adapter.connect(to: access.url) }
            #expect(try Data(contentsOf: access.url) == bytes)
            #expect(access.starts == 1 && access.stops == 1)
        }
    }

    @Test func bookmarkAndReadFailuresBalanceAccessAndSanitizePrivateDetails() throws {
        try withSourceFixture { _, access in
            access.bookmarkFails = true
            #expect(throws: LocalSourceError.denied) { try access.adapter.connect(to: access.url) }
            access.bookmarkFails = false
            access.readError = NSError(domain: "SyntheticError", code: 1, userInfo: [NSLocalizedDescriptionKey: "private-source-location"])
            #expect(throws: LocalSourceError.unreadable) { try access.adapter.connect(to: access.url) }
            #expect(access.starts == 2 && access.stops == 2)
            #expect(!LocalSourceError.unreadable.localizedDescription.contains("private-source-location"))
            #expect(LocalSourceAccess.sanitized(POSIXError(.ENOENT)) == .missing)
            #expect(LocalSourceAccess.sanitized(POSIXError(.EACCES)) == .denied)
        }
    }

    @Test func directoriesAndRemoteURLsAreRejected() throws {
        try withSourceFixture { fixture, access in
            #expect(throws: LocalSourceError.unreadable) { try LocalSourceAccess.readSnapshot(fixture.directory) }
            #expect(throws: LocalSourceError.unreadable) { try access.adapter.connect(to: URL(string: "https://example.invalid/plan.md")!) }
            #expect(access.starts == 0)
        }
    }

    @Test func changesUseStableIDsAndSeparateSourceCheckboxChanges() {
        let old = PlanParser.parse(sourceMarkdown)
        let changed = PlanParser.parse(sourceMarkdown
            .replacingOccurrences(of: "- [ ] #security", with: "- [x] #security")
            .replacingOccurrences(of: "- [x] #go Explore an interface", with: "- [ ] #go Explore a protocol"))
        let changes = PlanSourceChanges(from: old, to: changed)
        #expect(changes.added.map(\.title) == ["Explore a protocol"])
        #expect(changes.removed.map(\.title) == ["Explore an interface"])
        #expect(changes.completionChanged.map(\.title) == ["Model a small service"])
        #expect(changes.completionChanged.first?.sourceCompleted == true)
    }
}
