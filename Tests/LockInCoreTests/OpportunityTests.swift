import Foundation
import Testing
@testable import LockInCore

private func opportunity() -> CareerOpportunity {
    CareerOpportunity(company: "Example Studio", role: "Systems engineer", roleURL: URL(string: "https://example.com/roles/one")!,
                      nextAction: "Outline a project story", nextActionDate: Date(timeIntervalSince1970: 1_780_000_000),
                      notes: "Synthetic notes", evidence: [OpportunityEvidence(title: "Demo", url: URL(string: "https://example.org/demo")!)])
}

@Test func opportunityLegacyDecodeRetainsNilAndEmptyRemainsDistinct() throws {
    let original = AppState(plan: .sample)
    let bytes = try JSONEncoder().encode(original)
    #expect(!String(decoding: bytes, as: UTF8.self).contains("opportunities"))
    #expect(try StateStore.decode(bytes).opportunities == nil)
    var empty = original
    empty.opportunities = []
    #expect(try StateStore.decode(JSONEncoder().encode(empty)).opportunities == [])
    #expect(empty != original)
}

@Test func opportunityRoundtripPreservesEveryFieldAndIdentity() throws {
    var state = AppState(plan: .sample, opportunities: [opportunity()])
    for stage in OpportunityStage.allCases {
        state.opportunities?[0].stage = stage
        #expect(try StateStore.decode(JSONEncoder().encode(state)) == state)
    }
}

@Test(arguments: ["javascript:alert(1)", "file:///tmp/notes", "data:text/plain,hello", "mailto:test@example.com",
                  "https:///", "https://user:password@example.com/", "https://user@example.com", "//example.com",
                  "https://example.com/with space", "https://example.com\\@evil.test", "https://%0Aexample.com"])
func opportunityRejectsUnsafeLink(text: String) {
    #expect(throws: OpportunityError.self) { try OpportunityPipeline.validatedURL(text) }
}

@Test(arguments: ["https://example.com", "http://localhost:8080/demo", "HTTPS://example.org/path?q=a#section", "https://[::1]/demo"])
func opportunityAcceptsExplicitWebLink(text: String) throws {
    let parsed = try OpportunityPipeline.validatedURL(text)
    let url = try #require(parsed)
    try OpportunityPipeline.validateURL(url)
    #expect(try OpportunityPipeline.validatedURL(" \n ") == nil)
}

@Test(arguments: 0..<12)
func opportunityRejectsMalformedRecords(kind: Int) throws {
    var record = opportunity()
    switch kind {
    case 0: record.company = " \n"
    case 1: record.role = ""
    case 2: record.company = String(repeating: "a", count: 121)
    case 3: record.role = String(repeating: "a", count: 161)
    case 4: record.nextAction = String(repeating: "a", count: 501)
    case 5: record.notes = String(repeating: "a", count: 10_001)
    case 6: record.nextActionDate = Date(timeIntervalSince1970: .infinity)
    case 7: record.schemaVersion = 2
    case 8: record.evidence.append(record.evidence[0])
    case 9: record.evidence[0].title = ""
    case 10: record.evidence[0].url = URL(string: "file:///tmp/demo")!
    default: record.roleURL = URL(string: "https://user:pass@example.com")!
    }
    #expect(throws: OpportunityError.self) { try record.validate() }
    #expect(throws: StateStoreError.self) { try StateStore.validate(AppState(plan: .sample, opportunities: [record])) }
}

@Test func opportunityBoundsAndDuplicateIDsAreValidated() throws {
    var record = opportunity()
    record.notes = String(repeating: "n", count: 10_000)
    record.company = String(repeating: "c", count: 120)
    record.role = String(repeating: "r", count: 160)
    record.nextAction = String(repeating: "a", count: 500)
    record.nextActionDate = Date(timeIntervalSince1970: -10_000)
    try record.validate()
    #expect(throws: OpportunityError.self) { try OpportunityPipeline.validate([record, record]) }
    record.evidence = (0..<21).map { OpportunityEvidence(title: "Link \($0)", url: URL(string: "https://example.com")!) }
    #expect(throws: OpportunityError.self) { try record.validate() }
    #expect(throws: OpportunityError.self) {
        try OpportunityPipeline.validatedURL("https://example.com/" + String(repeating: "a", count: 2_048))
    }
}

@Test func opportunitySearchStageAndClockOrderingKeepEarlierPlansAvailable() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Santiago")!
    let now = calendar.date(from: DateComponents(year: 2026, month: 9, day: 6, hour: 12))!
    var earlier = opportunity(); earlier.nextActionDate = calendar.date(byAdding: .day, value: -1, to: now)
    var today = opportunity(); today.company = "Other studio"; today.nextActionDate = now
    var future = opportunity(); future.stage = .interview; future.nextActionDate = calendar.date(byAdding: .day, value: 1, to: now)
    var undated = opportunity(); undated.nextActionDate = nil
    var closed = opportunity(); closed.stage = .closed
    var noAction = opportunity(); noAction.nextAction = ""
    let records = [closed, undated, future, earlier, today, noAction]
    #expect(OpportunityPipeline.nextActions(records, at: now, calendar: calendar).map(\.id) == [today.id, future.id, earlier.id, undated.id])
    let advanced = calendar.date(byAdding: .day, value: 1, to: now)!
    #expect(OpportunityPipeline.nextActions(records, at: advanced, calendar: calendar).first?.id == future.id)
    #expect(OpportunityPipeline.matching(records, search: "OTHER").map(\.id) == [today.id])
    #expect(OpportunityPipeline.matching(records, search: "project story", stage: .interview).map(\.id) == [future.id])
    #expect(OpportunityPipeline.matching(records, stage: .closed).map(\.id) == [closed.id])
}

@Test func opportunityRestoreCountsReplacementsRetainsPlayAndLegacyClearsPipeline() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("state.json")
    let store = StateStore(url: url)
    var balance = PlayBalance()
    try balance.start(at: Date(timeIntervalSince1970: 1_780_000_000))
    let current = AppState(plan: .sample, playBalance: balance, opportunities: [opportunity(), opportunity()])
    try store.save(current)
    let bytes = try Data(contentsOf: url)
    let engine = BackupRestore(storeURL: url)
    let replacement = AppState(plan: .sample, opportunities: [opportunity()])
    let preview = try engine.preview(data: JSONEncoder().encode(replacement))
    #expect(preview.current?.opportunityCount == 2)
    #expect(preview.replacement.opportunityCount == 1)
    #expect(try Data(contentsOf: url) == bytes)
    let receipt = try engine.apply(preview, at: Date(timeIntervalSince1970: 1_780_000_100))
    #expect(receipt.state.opportunities == replacement.opportunities)
    #expect(receipt.state.playBalance == balance)
    let rollback = try #require(receipt.rollbackFileName)
    #expect(try Data(contentsOf: directory.appendingPathComponent(rollback)) == bytes)
    let legacy = try engine.preview(data: JSONEncoder().encode(AppState(plan: .sample)))
    #expect(legacy.current?.opportunityCount == 1)
    #expect(legacy.replacement.opportunityCount == 0)
    let restored = try engine.apply(legacy, at: Date(timeIntervalSince1970: 1_780_000_200))
    #expect(restored.state.opportunities == nil)
    #expect(restored.state.playBalance == balance)
}
