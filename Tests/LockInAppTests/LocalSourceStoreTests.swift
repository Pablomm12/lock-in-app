import Foundation
import Testing
@testable import LockInApp

@Suite @MainActor
struct LocalSourceStoreTests {
    @Test func missingConfigIsNormalAndRoundTripIsPrivate() throws {
        try withModelFixture { fixture in
            let store = LocalSourceStore(url: fixture.directory.appendingPathComponent("source.json"))
            #expect(try store.load() == nil)
            let record = LocalSourceRecord(bookmark: Data("synthetic-bookmark".utf8))
            try store.replace(with: record)
            #expect(try store.load() == record)
            let attributes = try FileManager.default.attributesOfItem(atPath: store.url.path)
            #expect((attributes[.posixPermissions] as? NSNumber)?.intValue == 0o600)
            try store.disconnect()
            try store.disconnect()
            #expect(try store.load() == nil)
        }
    }

    @Test func corruptFutureEmptyAndOversizedConfigurationsAreNotDefaults() throws {
        try withModelFixture { fixture in
            let store = LocalSourceStore(url: fixture.directory.appendingPathComponent("source.json"))
            let malformed = [Data("broken".utf8), Data(#"{"schemaVersion":2,"bookmark":"YQ=="}"#.utf8),
                             Data(#"{"schemaVersion":1,"bookmark":""}"#.utf8), Data(repeating: 32, count: 400_001)]
            for bytes in malformed {
                try bytes.write(to: store.url)
                #expect(throws: (any Error).self) { try store.load() }
                #expect(try Data(contentsOf: store.url) == bytes)
            }
            // Explicit reselect may replace a broken capability without touching study state.
            let record = LocalSourceRecord(bookmark: Data("replacement".utf8))
            try store.replace(with: record)
            #expect(try store.load() == record)
        }
    }

    @Test func invalidProposalDoesNotOverwriteValidConfig() throws {
        try withModelFixture { fixture in
            let store = LocalSourceStore(url: fixture.directory.appendingPathComponent("source.json"))
            let record = LocalSourceRecord(bookmark: Data("valid".utf8))
            try store.replace(with: record)
            #expect(throws: LocalSourceError.invalidConfiguration) { try store.replace(with: LocalSourceRecord(bookmark: Data())) }
            #expect(throws: LocalSourceError.invalidConfiguration) { try store.replace(with: LocalSourceRecord(bookmark: Data(repeating: 1, count: 256_001))) }
            #expect(try store.load() == record)
        }
    }

    @Test func danglingSymlinkIsNotMissingAndDisconnectNeverRemovesItsTarget() throws {
        try withModelFixture { fixture in
            let store = LocalSourceStore(url: fixture.directory.appendingPathComponent("source.json"))
            let target = fixture.directory.appendingPathComponent("missing.json")
            try FileManager.default.createSymbolicLink(at: store.url, withDestinationURL: target)
            #expect(throws: LocalSourceError.invalidConfiguration) { try store.load() }
            try store.disconnect()
            #expect(try store.load() == nil)
        }
    }

    @Test func configWriteFailureDoesNotRemoveOtherFiles() throws {
        try withModelFixture { fixture in
            let blocker = fixture.directory.appendingPathComponent("blocker")
            let bytes = Data("synthetic-preserved-data".utf8)
            try bytes.write(to: blocker)
            let store = LocalSourceStore(url: blocker.appendingPathComponent("source.json"))
            #expect(throws: LocalSourceError.configurationWriteFailed) {
                try store.replace(with: LocalSourceRecord(bookmark: Data("valid".utf8)))
            }
            #expect(try Data(contentsOf: blocker) == bytes)
        }
    }

    @Test func replacementDoesNotWriteThroughASymlinkToTheSource() throws {
        try withSourceFixture { fixture, access in
            let original = try Data(contentsOf: access.url)
            let store = LocalSourceStore(url: fixture.directory.appendingPathComponent("source.json"))
            try FileManager.default.createSymbolicLink(at: store.url, withDestinationURL: access.url)
            let record = LocalSourceRecord(bookmark: access.bookmark)
            try store.replace(with: record)
            #expect(try store.load() == record)
            #expect(try Data(contentsOf: access.url) == original)
        }
    }

    @Test func disconnectDoesNotRecursivelyDeleteMalformedConfigDirectory() throws {
        try withModelFixture { fixture in
            let store = LocalSourceStore(url: fixture.directory.appendingPathComponent("source.json"))
            try FileManager.default.createDirectory(at: store.url, withIntermediateDirectories: true)
            let child = store.url.appendingPathComponent("preserved.txt")
            let bytes = Data("synthetic-preserved-content".utf8)
            try bytes.write(to: child)
            #expect(throws: LocalSourceError.configurationWriteFailed) { try store.disconnect() }
            #expect(try Data(contentsOf: child) == bytes)
        }
    }
}
