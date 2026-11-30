import Foundation
import Testing
import LockInCore
@testable import LockInApp

@Suite @MainActor
struct AppModelSourceTests {
    private func model(_ fixture: ModelTestFixture, _ access: SourceTestAccess, sourceURL: URL? = nil) -> AppModel {
        AppModel(url: fixture.stateURL, now: { fixture.clock.date }, calendar: fixture.calendar,
                 sourceURL: sourceURL, sourceAdapter: access.adapter)
    }

    private func connect(_ model: AppModel, _ access: SourceTestAccess) throws {
        model.previewSourceConnection(to: access.url)
        let preview = try #require(model.sourcePreview)
        #expect(model.applySourcePreview(id: preview.id))
    }

    @Test func connectionAndRestartRefreshRequireExplicitApplyAndNeverWriteTheSource() throws {
        try withSourceFixture { fixture, access in
            try fixture.seed()
            let first = model(fixture, access)
            let originalState = first.state
            first.previewSourceConnection(to: access.url)
            #expect(first.state == originalState)
            #expect(!first.sourceConfigured)
            let preview = try #require(first.sourcePreview)
            #expect(first.applySourcePreview(id: preview.id))
            let saved = try fixture.savedState()
            let starts = access.starts
            let restarted = model(fixture, access)
            #expect(restarted.sourceConfigured)
            #expect(restarted.sourcePreview == nil)
            #expect(access.starts == starts) // launch doesn't read or auto-apply
            let updated = sourceMarkdown + "\n- [ ] #career Prepare a synthetic example"
            let bytes = Data(updated.utf8)
            try bytes.write(to: access.url)
            restarted.previewSourceRefresh()
            #expect(restarted.state == saved)
            let refreshed = try #require(restarted.sourcePreview)
            #expect(refreshed.changes.added.count == 1)
            #expect(restarted.applySourcePreview(id: refreshed.id))
            #expect(restarted.state.plan.tasks.count == saved.plan.tasks.count + 1)
            #expect(try Data(contentsOf: access.url) == bytes)
            #expect(access.starts == access.stops)
        }
    }

    @Test func cancelPreviewKeepsPreviousConnectionAndPlan() throws {
        try withSourceFixture { fixture, access in
            let model = model(fixture, access)
            let original = model.state
            model.previewSourceConnection(to: access.url)
            model.cancelSourcePreview()
            #expect(model.sourcePreview == nil)
            #expect(!model.sourceConfigured)
            #expect(model.state == original)
            let savedConnection = try LocalSourceStore(url: fixture.directory.appendingPathComponent("state.source.json")).load()
            #expect(savedConnection == nil)
        }
    }

    @Test func refreshPreservesLatestMatchingCheckmarksLogsBalanceFocusGoalAndSelectedWeek() throws {
        try withSourceFixture { fixture, access in
            var state = AppState(plan: PlanParser.parse(sourceMarkdown), selectedWeek: 2, weeklyGoalMinutes: 210)
            var balance = PlayBalance()
            try balance.start(at: fixture.clock.date)
            state.playBalance = balance
            state.completedTaskIDs = Set(state.plan.tasks.map(\.id))
            state.checkIns = [CheckIn(taskID: state.plan.tasks[1].id, track: .go, date: fixture.clock.date, minutes: 20)]
            try fixture.seed(state)
            let model = model(fixture, access)
            model.toggleFocus()
            let focus = model.focus
            try connect(model, access)
            let incoming = sourceMarkdown
                .replacingOccurrences(of: "- [x] #go Explore an interface\n", with: "")
                .replacingOccurrences(of: "- [ ] #security", with: "- [x] #security")
            try Data(incoming.utf8).write(to: access.url)
            model.previewSourceRefresh()
            let preview = try #require(model.sourcePreview)
            // A checkmark edit during review must be reconciled from current state.
            model.toggleTask(state.plan.tasks[2])
            #expect(model.applySourcePreview(id: preview.id))
            #expect(model.state.completedTaskIDs == [state.plan.tasks[0].id])
            #expect(model.state.checkIns == state.checkIns)
            #expect(model.state.playBalance == state.playBalance)
            #expect(model.focus == focus)
            #expect(model.state.weeklyGoalMinutes == 210)
            #expect(model.state.selectedWeek == 2)
        }
    }

    @Test func applyUsesReviewedSnapshotEvenIfFileChangesAgain() throws {
        try withSourceFixture { fixture, access in
            let model = model(fixture, access)
            model.previewSourceConnection(to: access.url)
            let reviewed = try #require(model.sourcePreview)
            try Data((sourceMarkdown + "\n- [ ] #go Unreviewed addition").utf8).write(to: access.url)
            #expect(model.applySourcePreview(id: reviewed.id))
            #expect(model.state.plan == reviewed.plan)
            model.previewSourceRefresh()
            #expect(model.sourcePreview?.changes.added.count == 1)
        }
    }

    @Test func sourceErrorsDoNotBlockStudyOrReplaceValidPlan() throws {
        try withSourceFixture { fixture, access in
            let model = model(fixture, access)
            try connect(model, access)
            let original = model.state.plan
            for failure in [LocalSourceError.denied, .missing, .invalidUTF8, .oversized, .unreadable] {
                access.readError = failure
                model.previewSourceRefresh()
                #expect(model.sourcePreview == nil)
                #expect(model.sourceMessage == failure.localizedDescription)
                #expect(!model.storageBlocked)
                #expect(model.state.plan == original)
                #expect(model.logStudy(track: .security, taskID: nil, minutes: 5, note: "Synthetic study"))
            }
            #expect(model.state.checkIns.count == 5)
        }
    }

    @Test func staleAndRevokedConnectionsCanBeReselected() throws {
        try withSourceFixture { fixture, access in
            let model = model(fixture, access)
            try connect(model, access)
            access.stale = true
            model.previewSourceRefresh()
            #expect(model.sourceMessage == LocalSourceError.stale.localizedDescription)
            #expect(model.sourcePreview == nil)
            access.stale = false
            access.resolutionFails = true
            model.previewSourceRefresh()
            #expect(model.sourceMessage == LocalSourceError.denied.localizedDescription)
            // Reselect uses the explicit file URL, not the revoked old capability.
            // The replacement capability must itself resolve at apply time.
            access.resolutionFails = false
            try connect(model, access)
            #expect(model.sourceMessage == nil)
        }
    }

    @Test func corruptConnectionOnRestartDoesNotBlockStudyAndCanBeExplicitlyReplaced() throws {
        try withSourceFixture { fixture, access in
            try fixture.seed()
            let configURL = fixture.directory.appendingPathComponent("state.source.json")
            let corrupt = Data("synthetic-broken-config".utf8)
            try corrupt.write(to: configURL)
            let restarted = model(fixture, access)
            #expect(restarted.sourceConfigured)
            #expect(restarted.sourceMessage == LocalSourceError.invalidConfiguration.localizedDescription)
            #expect(try Data(contentsOf: configURL) == corrupt)
            #expect(!restarted.storageBlocked)
            #expect(restarted.logStudy(track: .go, taskID: nil, minutes: 10, note: ""))
            try connect(restarted, access)
            #expect(try LocalSourceStore(url: configURL).load()?.bookmark == access.bookmark)
        }
    }

    @Test func disconnectKeepsAllStudyStateAndDoesNotTouchTheSource() throws {
        try withSourceFixture { fixture, access in
            let model = model(fixture, access)
            try connect(model, access)
            #expect(model.logStudy(track: .go, taskID: nil, minutes: 10, note: ""))
            let state = model.state
            let bytes = try Data(contentsOf: access.url)
            model.disconnectSource()
            #expect(!model.sourceConfigured)
            #expect(model.state == state)
            #expect(try Data(contentsOf: access.url) == bytes)
            #expect(!self.model(fixture, access).sourceConfigured)
        }
    }

    @Test func configSaveFailureKeepsPlanAndDoesNotBlockOrdinaryLogging() throws {
        try withSourceFixture { fixture, access in
            let blocker = fixture.directory.appendingPathComponent("blocker")
            try Data("synthetic-blocker".utf8).write(to: blocker)
            let model = model(fixture, access, sourceURL: blocker.appendingPathComponent("source.json"))
            let state = model.state
            model.previewSourceConnection(to: access.url)
            let preview = try #require(model.sourcePreview)
            #expect(!model.applySourcePreview(id: preview.id))
            #expect(model.state == state)
            #expect(!model.storageBlocked)
            #expect(model.sourceMessage == LocalSourceError.configurationWriteFailed.localizedDescription)
            #expect(model.logStudy(track: .go, taskID: nil, minutes: 10, note: ""))
        }
    }

    @Test func failedPlanSaveKeepsOldPlanAndExplainsSavedConnectionOnRestart() throws {
        try withSourceFixture { fixture, access in
            try fixture.seed()
            let model = model(fixture, access)
            let original = model.state
            model.previewSourceConnection(to: access.url)
            let preview = try #require(model.sourcePreview)
            // A real storage fault arising after preview.
            try Data("synthetic-corrupt-state".utf8).write(to: fixture.stateURL)
            #expect(!model.applySourcePreview(id: preview.id))
            #expect(model.state == original)
            #expect(model.sourceConfigured)
            #expect(model.sourceMessage?.contains("current plan was kept") == true)
            #expect(self.model(fixture, access).sourceConfigured)
        }
    }

    @Test func exportsAndProgressResetExcludeAndPreservePrivateConnection() throws {
        try withSourceFixture { fixture, access in
            let model = model(fixture, access)
            try connect(model, access)
            let json = try #require(model.exportData())
            let text = try #require(String(data: json, encoding: .utf8))
            #expect(!text.contains("bookmark"))
            #expect(!text.contains(access.bookmark.base64EncodedString()))
            #expect(!text.contains(access.url.path))
            let configURL = fixture.directory.appendingPathComponent("state.source.json")
            let config = try Data(contentsOf: configURL)
            model.resetProgress()
            #expect(try Data(contentsOf: configURL) == config)
            model.backupAndRecover()
            #expect(try Data(contentsOf: configURL) == config)
        }
    }

    @Test func anotherPlanImportInvalidatesARefreshPreview() throws {
        try withSourceFixture { fixture, access in
            let model = model(fixture, access)
            try connect(model, access)
            model.previewSourceRefresh()
            let old = try #require(model.sourcePreview)
            #expect(model.importPlan(PlanParser.parse("### W3\n- [ ] #go Another synthetic plan")))
            #expect(!model.applySourcePreview(id: old.id))
            #expect(model.state.plan.weeks == [3])
            #expect(model.sourceConfigured)
        }
    }

    @Test func failedOrCancelledReselectKeepsAnExistingConnection() throws {
        try withSourceFixture { fixture, access in
            let model = model(fixture, access)
            try connect(model, access)
            let state = model.state
            let configURL = fixture.directory.appendingPathComponent("state.source.json")
            let config = try Data(contentsOf: configURL)
            access.bookmarkFails = true
            model.previewSourceConnection(to: access.url)
            #expect(model.sourcePreview == nil)
            #expect(model.sourceConfigured)
            #expect(model.state == state)
            #expect(try Data(contentsOf: configURL) == config)
            access.bookmarkFails = false
            try Data((sourceMarkdown + "\n- [ ] #go Reselect addition").utf8).write(to: access.url)
            model.previewSourceConnection(to: access.url)
            #expect(model.sourcePreview != nil)
            model.cancelSourcePreview()
            #expect(model.state == state)
            #expect(try Data(contentsOf: configURL) == config)
        }
    }

    @Test(arguments: [true, false])
    func sourceUncheckReflectsSnapshotWhileKeepingMatchingLocalCompletion(locallyChecked: Bool) throws {
        try withSourceFixture { fixture, access in
            var state = AppState(plan: PlanParser.parse(sourceMarkdown))
            let goTask = state.plan.tasks[1]
            if locallyChecked { state.completedTaskIDs.insert(goTask.id) }
            try fixture.seed(state)
            let model = model(fixture, access)
            try connect(model, access)
            let incoming = sourceMarkdown.replacingOccurrences(of: "- [x] #go", with: "- [ ] #go")
            try Data(incoming.utf8).write(to: access.url)
            model.previewSourceRefresh()
            let preview = try #require(model.sourcePreview)
            #expect(preview.changes.completionChanged.map(\.id) == [goTask.id])
            #expect(model.applySourcePreview(id: preview.id))
            #expect(model.isCompleted(model.state.plan.tasks[1]) == locallyChecked)
        }
    }
}
