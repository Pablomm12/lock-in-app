import Foundation
import Testing
import LockInCore
@testable import LockInApp

private func conflictOpportunity() -> CareerOpportunity {
    CareerOpportunity(company: "Synthetic Studio", role: "Platform engineer", notes: "Opening notes")
}

@Test(arguments: [false, true]) @MainActor
func staleOpportunityEditorCannotUndoArchiveOrLoseEvidence(addEvidence: Bool) throws {
    try withModelFixture { f in
        let model = f.makeModel() // App-level shared model, as used by all windows.
        let record = conflictOpportunity()
        #expect(model.saveOpportunity(record, replacing: nil))
        var firstWindow = OpportunityEditorDraft(record: record, date: f.clock.date)
        firstWindow.company = "Synthetic Studio Updated"
        firstWindow.notes = "Keep these unsaved changes"
        let openingClock = f.clock.date
        #expect(model.setOpportunityStage(id: record.id, stage: .closed))
        if addEvidence {
            let current = try #require(model.opportunities.first)
            var secondWindow = OpportunityEditorDraft(record: current, date: f.clock.date)
            secondWindow.evidence.append(OpportunityEvidenceDraft(title: "Newer project", url: "https://example.com/new"))
            #expect(model.saveOpportunity(try secondWindow.opportunity(), replacing: secondWindow.baseline))
        }
        let latest = try #require(model.opportunities.first)
        let bytes = try Data(contentsOf: f.stateURL)
        let proposed = try firstWindow.opportunity()
        let baseline = firstWindow.baseline
        let xp = model.summary.totalXP
        for _ in 0..<2 {
            #expect(!model.saveOpportunity(proposed, replacing: baseline))
            #expect(model.opportunities == [latest])
            #expect(try Data(contentsOf: f.stateURL) == bytes)
            #expect(f.makeModel().opportunities == [latest])
            #expect(!model.storageBlocked)
            #expect(model.notice == nil)
            #expect(model.summary.totalXP == xp)
        }
        #expect(f.clock.date == openingClock) // No timestamp can distinguish these saves.
        #expect(firstWindow.baseline == record)
        #expect(try firstWindow.opportunity() == proposed) // Failed save preserves the working copy.
        #expect(firstWindow.conflictMessage(in: model.opportunities)?.contains("open Edit again") == true)
        #expect(model.issue?.message.contains("Copy any changes") == true)
        let reopened = OpportunityEditorDraft(record: latest, date: f.clock.date)
        #expect(reopened.conflictMessage(in: model.opportunities) == nil)
        #expect(try reopened.opportunity().stage == .closed)
        #expect(try reopened.opportunity().evidence == latest.evidence)
    }
}

@Test @MainActor func opportunityEditorsAtTheSameClockUseExactOpeningRecords() throws {
    try withModelFixture { f in
        let model = f.makeModel()
        let record = conflictOpportunity()
        #expect(model.saveOpportunity(record, replacing: nil))
        var windowA = OpportunityEditorDraft(record: record, date: f.clock.date)
        var windowB = OpportunityEditorDraft(record: record, date: f.clock.date)
        windowA.nextAction = "Prepare a project story"
        windowB.notes = "Another window's unsaved notes"
        let saved = try windowA.opportunity()
        #expect(model.saveOpportunity(saved, replacing: windowA.baseline))
        let bytes = try Data(contentsOf: f.stateURL)
        #expect(!model.saveOpportunity(try windowB.opportunity(), replacing: windowB.baseline))
        #expect(model.opportunities == [saved])
        #expect(try Data(contentsOf: f.stateURL) == bytes)
        #expect(windowB.notes == "Another window's unsaved notes")
        #expect(windowB.baseline == record)
    }
}

@Test @MainActor func staleOpportunityDeletionRequiresReviewOfNewerContent() throws {
    try withModelFixture { f in
        let model = f.makeModel()
        let record = conflictOpportunity()
        #expect(model.saveOpportunity(record, replacing: nil))
        let deletionReview = try #require(model.opportunities.first)
        var changed = record
        changed.role = "Senior platform engineer"
        changed.notes = "New notes added after confirmation opened"
        changed.evidence = [OpportunityEvidence(title: "Newer project", url: URL(string: "https://example.org/new")!)]
        #expect(model.saveOpportunity(changed, replacing: record))
        let bytes = try Data(contentsOf: f.stateURL)
        #expect(!model.deleteOpportunity(reviewed: deletionReview))
        #expect(model.opportunities == [changed])
        #expect(try Data(contentsOf: f.stateURL) == bytes)
        #expect(!model.storageBlocked)
        #expect(model.notice == nil)
        #expect(model.issue?.message.contains("Review its current details") == true)
        #expect(model.deleteOpportunity(reviewed: changed))
        #expect(f.makeModel().opportunities.isEmpty)
        #expect(!model.deleteOpportunity(reviewed: deletionReview))
    }
}

@Test @MainActor func deletedOpportunityEditorCannotRecreateItsRecord() throws {
    try withModelFixture { f in
        let model = f.makeModel()
        let record = conflictOpportunity()
        #expect(model.saveOpportunity(record, replacing: nil))
        var draft = OpportunityEditorDraft(record: record, date: f.clock.date)
        draft.notes = "Keep this draft after deletion"
        #expect(model.deleteOpportunity(reviewed: record))
        let bytes = try Data(contentsOf: f.stateURL)
        #expect(!model.saveOpportunity(try draft.opportunity(), replacing: draft.baseline))
        #expect(try Data(contentsOf: f.stateURL) == bytes)
        #expect(model.opportunities.isEmpty)
        #expect(draft.notes == "Keep this draft after deletion")
        #expect(draft.conflictMessage(in: model.opportunities)?.contains("no longer saved") == true)
    }
}

@Test @MainActor func opportunityCreationAndCurrentEditsKeepTheirExistingSemantics() throws {
    try withModelFixture { f in
        let model = f.makeModel()
        var newDraft = OpportunityEditorDraft(date: f.clock.date)
        newDraft.company = "Synthetic Studio"
        newDraft.role = "Systems engineer"
        #expect(newDraft.isNew)
        #expect(newDraft.baseline == nil)
        #expect(newDraft.conflictMessage(in: model.opportunities) == nil)
        let record = try newDraft.opportunity()
        #expect(model.saveOpportunity(record, replacing: newDraft.baseline))
        let bytes = try Data(contentsOf: f.stateURL)
        #expect(!model.saveOpportunity(record, replacing: nil)) // Creation cannot replace an existing UUID.
        #expect(try Data(contentsOf: f.stateURL) == bytes)
        #expect(newDraft.conflictMessage(in: model.opportunities) != nil)
        var editor = OpportunityEditorDraft(record: record, date: f.clock.date)
        #expect(!editor.isNew)
        #expect(editor.conflictMessage(in: model.opportunities) == nil)
        #expect(model.saveOpportunity(try editor.opportunity(), replacing: editor.baseline)) // Unchanged edit is valid.
        editor.notes = "A valid new note"
        let changed = try editor.opportunity()
        #expect(model.saveOpportunity(changed, replacing: editor.baseline))
        #expect(f.makeModel().opportunities == [changed])
        var otherIdentity = changed; otherIdentity.id = UUID()
        let latest = try Data(contentsOf: f.stateURL)
        #expect(!model.saveOpportunity(otherIdentity, replacing: changed))
        #expect(try Data(contentsOf: f.stateURL) == latest)
    }
}

@Test @MainActor func editingAnUnchangedOpportunityPreservesOtherWindowChanges() throws {
    try withModelFixture { f in
        let model = f.makeModel()
        let first = conflictOpportunity()
        var second = conflictOpportunity(); second.company = "Synthetic Research"
        #expect(model.saveOpportunity(first, replacing: nil))
        #expect(model.saveOpportunity(second, replacing: nil))
        var firstWindow = OpportunityEditorDraft(record: first, date: f.clock.date)
        firstWindow.notes = "First record edit"
        #expect(model.setOpportunityStage(id: second.id, stage: .interview))
        let changedSecond = try #require(model.opportunities.first { $0.id == second.id })
        #expect(firstWindow.conflictMessage(in: model.opportunities) == nil)
        #expect(model.saveOpportunity(try firstWindow.opportunity(), replacing: firstWindow.baseline))
        #expect(model.opportunities.first { $0.id == second.id } == changedSecond)
        #expect(f.makeModel().opportunities.first { $0.id == second.id } == changedSecond)
    }
}
