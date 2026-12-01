import Foundation
import Testing
import LockInCore
@testable import LockInApp

private func careerRecord() -> CareerOpportunity {
    CareerOpportunity(company: "Example Works", role: "Platform engineer", roleURL: URL(string: "https://example.com/role")!,
                      nextAction: "Review a synthetic project", notes: "Synthetic only",
                      evidence: [OpportunityEvidence(title: "Project", url: URL(string: "https://example.org/project")!)])
}

@Test @MainActor func opportunityCRUDRelaunchStagesArchiveAndDeletion() throws {
    try withModelFixture { f in
        let model = f.makeModel()
        #expect(model.opportunities.isEmpty)
        #expect(model.state.opportunities == nil)
        var record = careerRecord()
        record.nextActionDate = f.clock.date.addingTimeInterval(-86_400)
        #expect(model.saveOpportunity(record, replacing: nil))
        let id = record.id
        #expect(f.makeModel().opportunities == [record])
        let baseline = record
        record.company = "Example Research"
        record.notes += "\nSecond note"
        #expect(model.saveOpportunity(record, replacing: baseline))
        for stage in OpportunityStage.allCases {
            #expect(model.setOpportunityStage(id: id, stage: stage))
            #expect(f.makeModel().opportunities.first?.stage == stage)
            #expect(f.makeModel().opportunities.first?.id == id)
        }
        #expect(model.opportunities.count == 1)
        #expect(model.opportunityActions.isEmpty)
        #expect(model.setOpportunityStage(id: id, stage: .saved))
        #expect(model.opportunityActions.first?.id == id)
        let deletionReview = try #require(model.opportunities.first)
        #expect(model.deleteOpportunity(reviewed: deletionReview))
        #expect(f.makeModel().state.opportunities == [])
    }
}

@Test @MainActor func opportunityChangesGrantNoXPAndPreserveFocusAndPlay() throws {
    try withModelFixture { f in
        var initial = f.syntheticState()
        var play = PlayBalance(); try play.start(at: f.clock.date)
        initial.playBalance = play
        try f.seed(initial)
        let model = f.makeModel()
        model.toggleFocus()
        let focus = model.focus
        let focusBytes = try Data(contentsOf: f.focusURL)
        let xp = model.summary.totalXP
        let record = careerRecord()
        #expect(model.saveOpportunity(record, replacing: nil))
        #expect(model.setOpportunityStage(id: record.id, stage: .applied))
        let deletionReview = try #require(model.opportunities.first)
        #expect(model.deleteOpportunity(reviewed: deletionReview))
        #expect(model.summary.totalXP == xp)
        #expect(model.state.playBalance == play)
        #expect(model.focus.id == focus.id)
        #expect(try Data(contentsOf: f.focusURL) == focusBytes)
        #expect(model.state.checkIns == initial.checkIns)
        #expect(model.state.completedTaskIDs == initial.completedTaskIDs)
    }
}

@Test @MainActor func opportunityImportResetExportAndRestoreRespectBoundaries() throws {
    try withModelFixture { f in
        try f.seed()
        let model = f.makeModel()
        let record = careerRecord()
        #expect(model.saveOpportunity(record, replacing: nil))
        #expect(model.importPlan(StudyPlan(title: "Another synthetic plan", tasks: [PlanTask(id: "new", title: "Sketch", track: .career, week: 1)])))
        #expect(model.opportunities == [record])
        model.logStudy(track: .career, taskID: nil, minutes: 15, note: "Synthetic")
        model.resetProgress()
        #expect(model.opportunities == [record])
        #expect(model.state.checkIns.isEmpty)
        let exported = try #require(model.exportData())
        #expect(try StateStore.decode(exported).opportunities == [record])
        let exportedText = String(decoding: exported, as: UTF8.self)
        #expect(!exportedText.contains(f.directory.path))
        let selected = f.directory.appendingPathComponent("backup.json")
        try exported.write(to: selected)
        #expect(model.deleteOpportunity(reviewed: record))
        model.prepareRestore(fileURL: selected)
        let draft = try #require(model.restoreDraft)
        #expect(draft.preview.current?.opportunityCount == 0)
        #expect(draft.preview.replacement.opportunityCount == 1)
        #expect(model.confirmRestore(id: draft.id))
        #expect(f.makeModel().opportunities == [record])
    }
}

@Test @MainActor func opportunityInvalidEditsDoNotWriteOrBlockGoodEdits() throws {
    try withModelFixture { f in
        let model = f.makeModel()
        let record = careerRecord()
        #expect(model.saveOpportunity(record, replacing: nil))
        let bytes = try Data(contentsOf: f.stateURL)
        var invalid = record; invalid.role = " "
        #expect(!model.saveOpportunity(invalid, replacing: record))
        #expect(!model.storageBlocked)
        #expect(model.notice == nil)
        #expect(model.opportunities == [record])
        #expect(!model.saveOpportunity(record, replacing: nil))
        #expect(!model.saveOpportunity(careerRecord(), replacing: record))
        #expect(try Data(contentsOf: f.stateURL) == bytes)
        #expect(model.setOpportunityStage(id: record.id, stage: .preparing))
    }
}

@Test(arguments: ["corrupt", "future", "duplicate", "missing", "directory"])
@MainActor func opportunityFailedSaveKeepsVisibleOldRecordsAndClearsSuccess(failure: String) throws {
    try withModelFixture { f in
        let model = f.makeModel()
        let record = careerRecord()
        #expect(model.saveOpportunity(record, replacing: nil))
        #expect(model.notice != nil)
        if failure == "missing" || failure == "directory" {
            try FileManager.default.removeItem(at: f.stateURL)
            if failure == "directory" { try FileManager.default.createDirectory(at: f.stateURL, withIntermediateDirectories: true) }
        } else {
            var state = try f.savedState()
            if failure == "future" { state.schemaVersion = 2 }
            if failure == "duplicate" { state.opportunities = [record, record] }
            let bytes = failure == "corrupt" ? Data("broken".utf8) : try JSONEncoder().encode(state)
            try bytes.write(to: f.stateURL)
        }
        let before = try? Data(contentsOf: f.stateURL)
        #expect(!model.setOpportunityStage(id: record.id, stage: .interview))
        #expect(model.opportunities == [record])
        #expect(model.notice == nil)
        #expect(model.storageBlocked)
        #expect((try? Data(contentsOf: f.stateURL)) == before)
        model.retryStorage()
        #expect(model.storageBlocked)
        #expect(model.opportunities == [record])
    }
}

@Test @MainActor func opportunityClockReordersActionsWithoutSaving() throws {
    try withModelFixture { f in
        let model = f.makeModel()
        var first = careerRecord(); first.nextActionDate = f.clock.date
        var second = careerRecord(); second.nextActionDate = f.clock.date.addingTimeInterval(86_400)
        #expect(model.saveOpportunity(first, replacing: nil))
        #expect(model.saveOpportunity(second, replacing: nil))
        let bytes = try Data(contentsOf: f.stateURL)
        #expect(model.opportunityActions.first?.id == first.id)
        f.clock.advance(86_400)
        #expect(model.opportunityActions.first?.id == second.id)
        #expect(try Data(contentsOf: f.stateURL) == bytes)
    }
}

@Test @MainActor func opportunityEditorDraftCancellationIdentityAndLinkValidation() throws {
    let record = careerRecord()
    var draft = OpportunityEditorDraft(record: record, date: .distantPast)
    #expect(try draft.opportunity() == record)
    draft.company = "Another synthetic company"
    draft.hasDate = true
    draft.date = Date(timeIntervalSince1970: -86_400)
    let edited = try draft.opportunity()
    #expect(edited.id == record.id)
    #expect(edited.evidence[0].id == record.evidence[0].id)
    #expect(record.company == "Example Works")
    draft.roleURL = "javascript:alert(1)"
    #expect(throws: OpportunityError.self) { try draft.opportunity() }
    draft.roleURL = ""
    draft.evidence[0].url = ""
    #expect(throws: OpportunityError.self) { try draft.opportunity() }
}

@Test @MainActor func opportunitySourceRefreshRetainsRecordsAndPrivateConfig() throws {
    try withSourceFixture { f, access in
        let model = AppModel(url: f.stateURL, now: { f.clock.date }, calendar: f.calendar, sourceAdapter: access.adapter)
        let record = careerRecord()
        #expect(model.saveOpportunity(record, replacing: nil))
        model.previewSourceConnection(to: access.url)
        let connection = try #require(model.sourcePreview)
        #expect(model.applySourcePreview(id: connection.id))
        let configURL = f.directory.appendingPathComponent("state.source.json")
        let configBytes = try Data(contentsOf: configURL)
        let sourceBytes = Data((sourceMarkdown + "\n- [ ] #career A new synthetic step").utf8)
        try sourceBytes.write(to: access.url)
        model.previewSourceRefresh()
        let refresh = try #require(model.sourcePreview)
        #expect(model.applySourcePreview(id: refresh.id))
        #expect(model.opportunities == [record])
        #expect(f.makeModel().opportunities == [record])
        #expect(try Data(contentsOf: access.url) == sourceBytes)
        #expect(try Data(contentsOf: configURL) == configBytes)
        let json = String(decoding: try #require(model.exportData()), as: UTF8.self)
        #expect(!json.contains("synthetic-private-capability"))
        #expect(!json.contains(access.url.path))
    }
}
