import Foundation
import Testing
import LockInCore
@testable import LockInApp

@Suite @MainActor
struct SourceLocationSafetyTests {
    @Test(arguments: ["state.json", "state.focus.json", "state.source.json"])
    func nativeConnectionRejectsAppOwnedFilesWithoutReplacingBytes(name: String) throws {
        try withModelFixture { fixture in
            let source = fixture.directory.appendingPathComponent(name)
            let original = Data(sourceMarkdown.utf8)
            try original.write(to: source)
            let model = fixture.makeModel()
            let blocked = model.storageBlocked
            let oldPlan = model.state.plan
            model.previewSourceConnection(to: source)
            #expect(model.sourcePreview == nil)
            #expect(model.sourceMessage == LocalSourceError.reservedLocation.localizedDescription)
            #expect(model.state.plan == oldPlan)
            #expect(model.storageBlocked == blocked)
            #expect(try Data(contentsOf: source) == original)
        }
    }

    @Test(arguments: ["parent-symlink", "file-symlink", "hard-link", "case-variant", "finder-alias"])
    func nativeFilesystemAliasesOfConfigAreRejected(kind: String) throws {
        try withModelFixture { fixture in
            let source = fixture.directory.appendingPathComponent("state.source.json")
            let original = Data(sourceMarkdown.utf8)
            try original.write(to: source)
            let alias = fixture.directory.appendingPathComponent("synthetic-alias")
            let selected: URL
            switch kind {
            case "parent-symlink":
                try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: fixture.directory)
                selected = alias.appendingPathComponent(source.lastPathComponent)
            case "file-symlink":
                try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: source)
                selected = alias
            case "hard-link":
                try FileManager.default.linkItem(at: source, to: alias)
                selected = alias
            case "case-variant":
                selected = fixture.directory.appendingPathComponent("STATE.SOURCE.JSON")
                // This alias exists only on a case-insensitive volume.
                guard FileManager.default.fileExists(atPath: selected.path) else { return }
            default:
                #if os(macOS)
                let bookmark = try source.bookmarkData(options: .suitableForBookmarkFile, includingResourceValuesForKeys: nil, relativeTo: nil)
                try URL.writeBookmarkData(bookmark, to: alias)
                selected = alias
                #else
                return
                #endif
            }
            let model = fixture.makeModel()
            model.previewSourceConnection(to: selected)
            #expect(model.sourcePreview == nil)
            #expect(model.sourceMessage == LocalSourceError.reservedLocation.localizedDescription)
            #expect(try Data(contentsOf: source) == original)
            #expect(!model.storageBlocked)
        }
    }

    @Test(arguments: ["state.json.synthetic.backup", "state.focus.json.synthetic.reset.backup", ".source-synthetic.tmp"])
    func reservedBackupAndTemporaryTargetsAreRejected(name: String) throws {
        try withModelFixture { fixture in
            let source = fixture.directory.appendingPathComponent(name)
            let bytes = Data(sourceMarkdown.utf8)
            try bytes.write(to: source)
            let model = fixture.makeModel()
            model.previewSourceConnection(to: source)
            #expect(model.sourcePreview == nil)
            #expect(model.sourceMessage == LocalSourceError.reservedLocation.localizedDescription)
            #expect(try Data(contentsOf: source) == bytes)
        }
    }

    @Test func applyRejectsAReviewedSourceMovedIntoTheConfigLocation() throws {
        try withSourceFixture { fixture, access in
            let model = AppModel(url: fixture.stateURL, sourceAdapter: access.adapter)
            let oldPlan = model.state.plan
            model.previewSourceConnection(to: access.url)
            let preview = try #require(model.sourcePreview)
            let config = fixture.directory.appendingPathComponent("state.source.json")
            let original = try Data(contentsOf: access.url)
            try FileManager.default.moveItem(at: access.url, to: config)
            access.resolvedURL = config // a bookmark follows its moved file
            #expect(!model.applySourcePreview(id: preview.id))
            #expect(model.sourceMessage == LocalSourceError.reservedLocation.localizedDescription)
            #expect(try Data(contentsOf: config) == original)
            #expect(model.state.plan == oldPlan)
            #expect(!model.storageBlocked)
            #expect(access.starts == access.stops)
        }
    }

    @Test func applyRechecksASelectionSymlinkEvenIfBookmarkStillResolvesSafeFile() throws {
        try withSourceFixture { fixture, access in
            let selected = fixture.directory.appendingPathComponent("selected.md")
            try FileManager.default.createSymbolicLink(at: selected, withDestinationURL: access.url)
            let model = AppModel(url: fixture.stateURL, sourceAdapter: access.adapter)
            model.previewSourceConnection(to: selected)
            let preview = try #require(model.sourcePreview)
            let config = fixture.directory.appendingPathComponent("state.source.json")
            let bytes = Data(sourceMarkdown.utf8)
            try bytes.write(to: config)
            try FileManager.default.removeItem(at: selected)
            try FileManager.default.createSymbolicLink(at: selected, withDestinationURL: config)
            #expect(!model.applySourcePreview(id: preview.id))
            #expect(model.sourceMessage == LocalSourceError.reservedLocation.localizedDescription)
            #expect(try Data(contentsOf: config) == bytes)
            #expect(access.starts == access.stops)
        }
    }

    @Test func applyDetectsNewHardLinkCollisionAndLeavesTheExistingSafeSourceUntouched() throws {
        try withSourceFixture { fixture, access in
            let model = AppModel(url: fixture.stateURL, sourceAdapter: access.adapter)
            model.previewSourceConnection(to: access.url)
            let preview = try #require(model.sourcePreview)
            let bytes = try Data(contentsOf: access.url)
            let config = fixture.directory.appendingPathComponent("state.source.json")
            try FileManager.default.linkItem(at: access.url, to: config)
            #expect(!model.applySourcePreview(id: preview.id))
            #expect(model.sourceMessage == LocalSourceError.reservedLocation.localizedDescription)
            #expect(try Data(contentsOf: access.url) == bytes)
            #expect(try Data(contentsOf: config) == bytes)
        }
    }

    @Test func refreshAndItsApplyBothCheckTheResolvedLocation() throws {
        try withSourceFixture { fixture, access in
            let model = AppModel(url: fixture.stateURL, sourceAdapter: access.adapter)
            model.previewSourceConnection(to: access.url)
            #expect(model.applySourcePreview(id: try #require(model.sourcePreview).id))
            let stateBytes = try Data(contentsOf: fixture.stateURL)
            access.resolvedURL = fixture.stateURL
            model.previewSourceRefresh()
            #expect(model.sourcePreview == nil)
            #expect(model.sourceMessage == LocalSourceError.reservedLocation.localizedDescription)
            access.resolvedURL = nil
            model.previewSourceRefresh()
            let preview = try #require(model.sourcePreview)
            access.resolvedURL = fixture.stateURL
            #expect(!model.applySourcePreview(id: preview.id))
            #expect(model.sourceMessage == LocalSourceError.reservedLocation.localizedDescription)
            #expect(try Data(contentsOf: fixture.stateURL) == stateBytes)
            #expect(!model.storageBlocked)
            #expect(access.starts == access.stops)
        }
    }

    @Test func safePlanAndItsSymlinkBesideStorageStillConnectAndApply() throws {
        try withSourceFixture { fixture, access in
            let selected = fixture.directory.appendingPathComponent("safe-selection.md")
            try FileManager.default.createSymbolicLink(at: selected, withDestinationURL: access.url)
            let bytes = try Data(contentsOf: access.url)
            let model = AppModel(url: fixture.stateURL, sourceAdapter: access.adapter)
            model.previewSourceConnection(to: selected)
            let preview = try #require(model.sourcePreview)
            #expect(model.applySourcePreview(id: preview.id))
            #expect(model.state.plan == PlanParser.parse(sourceMarkdown))
            #expect(try Data(contentsOf: access.url) == bytes)
            #expect(access.starts == access.stops)
        }
    }
}
