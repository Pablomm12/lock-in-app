import Foundation
import Testing
import LockInCore
@testable import LockInApp

@MainActor
struct SettingsReviewTests {
    private func backup(in f: ModelTestFixture) throws -> URL {
        let url = f.directory.appendingPathComponent("backup.json")
        try JSONEncoder().encode(AppState(plan: .sample)).write(to: url)
        return url
    }

    private func sourceModel(_ f: ModelTestFixture) throws -> (AppModel, URL, URL) {
        let first = f.directory.appendingPathComponent("First.md")
        let second = f.directory.appendingPathComponent("Second.md")
        let data = Data("# Synthetic\n### W1\n- [ ] #go Explore a protocol".utf8)
        try data.write(to: first)
        try data.write(to: second)
        let access = LocalSourceAccess(
            makeBookmark: { Data($0.path.utf8) },
            resolve: { ResolvedLocalSource(url: URL(fileURLWithPath: String(decoding: $0, as: UTF8.self)), isStale: false) },
            startAccess: { _ in true }, stopAccess: { _ in }, read: { _ in data })
        return (AppModel(url: f.stateURL, now: { f.clock.date }, calendar: f.calendar,
                        sourceAdapter: LocalPlanSource(access: access)), first, second)
    }

    @Test func oldPresentationDismissalCannotClearANewerRestoreReview() throws {
        try withModelFixture { f in
            try f.seed()
            let model = f.makeModel()
            let url = try backup(in: f)
            model.prepareRestore(fileURL: url)
            let first = try #require(model.restoreDraft?.id)
            let oldBinding = SettingsView(model: model).reviewBinding
            model.prepareRestore(fileURL: url)
            let second = try #require(model.restoreDraft?.id)
            model.cancelRestorePreview(id: first)
            oldBinding.wrappedValue = nil
            #expect(model.restoreDraft?.id == second)
            SettingsView(model: model).reviewBinding.wrappedValue = nil
            #expect(model.restoreDraft == nil)
        }
    }

    @Test func oldSourceDismissalCannotClearNewRestore() throws {
        try withModelFixture { f in
            try f.seed()
            let (model, source, _) = try sourceModel(f)
            model.previewSourceConnection(to: source)
            #expect(model.sourcePreview != nil)
            let oldBinding = SettingsView(model: model).reviewBinding
            model.prepareRestore(fileURL: try backup(in: f))
            let id = try #require(model.restoreDraft?.id)
            oldBinding.wrappedValue = nil
            #expect(model.restoreDraft?.id == id)
        }
    }

    @Test func oldRestoreDismissalCannotClearNewSource() throws {
        try withModelFixture { f in
            try f.seed()
            let (model, source, _) = try sourceModel(f)
            model.prepareRestore(fileURL: try backup(in: f))
            let oldBinding = SettingsView(model: model).reviewBinding
            model.cancelRestorePreview(id: try #require(model.restoreDraft?.id))
            model.previewSourceConnection(to: source)
            let id = try #require(model.sourcePreview?.id)
            oldBinding.wrappedValue = nil
            #expect(model.sourcePreview?.id == id)
        }
    }

    @Test func oldSourceDismissalAndCancelCannotClearANewerSource() throws {
        try withModelFixture { f in
            try f.seed()
            let (model, first, second) = try sourceModel(f)
            model.previewSourceConnection(to: first)
            let oldID = try #require(model.sourcePreview?.id)
            let oldBinding = SettingsView(model: model).reviewBinding
            model.previewSourceConnection(to: second)
            let newID = try #require(model.sourcePreview?.id)
            model.cancelSourcePreview(id: oldID)
            oldBinding.wrappedValue = nil
            #expect(model.sourcePreview?.id == newID)
            SettingsView(model: model).reviewBinding.wrappedValue = nil
            #expect(model.sourcePreview == nil)
        }
    }
}
