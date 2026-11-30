import Foundation
import Testing
@testable import LockInCore

private let playEpoch = Date(timeIntervalSince1970: 1_795_996_800) // Synthetic Monday.
private var playCalendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}

@Test func playDefaultsAndBoundarySurviveRelaunch() throws {
    var balance = PlayBalance()
    #expect(balance.allowanceMinutes == 180)
    #expect(balance.remainingPlaySeconds == 10_800)
    try balance.start(at: playEpoch)
    let restored = try JSONDecoder().decode(PlayBalance.self, from: JSONEncoder().encode(balance))
    #expect(restored.snapshot(at: playEpoch.addingTimeInterval(10_799)).remainingPlaySeconds == 1)
    let boundary = restored.snapshot(at: playEpoch.addingTimeInterval(10_800))
    #expect(boundary.isLocked && !boundary.isPlaying)
    #expect(boundary.recoveryStartedAt == playEpoch.addingTimeInterval(10_800))
    #expect(restored.snapshot(at: playEpoch.addingTimeInterval(86_400)).playedSeconds == 10_800)
    #expect(balance.playedSeconds == 0) // Display projections do not mutate storage.
}

@Test func pausedPlayDoesNotConsumeTimeOrMoveRepeatedStart() throws {
    var balance = PlayBalance()
    try balance.start(at: playEpoch)
    try balance.start(at: playEpoch.addingTimeInterval(10))
    try balance.pause(at: playEpoch.addingTimeInterval(60.5))
    #expect(balance.playedSeconds == 60.5)
    #expect(balance.snapshot(at: playEpoch.addingTimeInterval(500)).playedSeconds == 60.5)
    try balance.start(at: playEpoch.addingTimeInterval(500))
    try balance.pause(at: playEpoch.addingTimeInterval(560))
    #expect(balance.playedSeconds == 120.5)
    try balance.validate()
}

@Test func recoveryCannotBePrebankedOrStartedAgain() throws {
    var balance = PlayBalance()
    #expect(try !balance.creditWork(from: playEpoch, to: playEpoch.addingTimeInterval(10_800), now: playEpoch.addingTimeInterval(10_800)))
    try balance.start(at: playEpoch)
    try balance.settle(at: playEpoch.addingTimeInterval(10_800))
    #expect(throws: PlayBalanceError.self) { try balance.start(at: playEpoch.addingTimeInterval(11_000)) }
    #expect(try !balance.creditWork(from: playEpoch, to: playEpoch.addingTimeInterval(10_800), now: playEpoch.addingTimeInterval(10_800)))
    #expect(balance.creditedSeconds == 0)
}

@Test func productiveIntervalsClipAtLockAndDoNotDoubleCountOverlaps() throws {
    var balance = PlayBalance()
    try balance.start(at: playEpoch)
    let lock = playEpoch.addingTimeInterval(10_800)
    let end = lock.addingTimeInterval(5_400)
    #expect(try !balance.creditWork(from: playEpoch, to: end, now: end))
    #expect(balance.creditedSeconds == 5_400)
    #expect(try !balance.creditWork(from: lock.addingTimeInterval(900), to: end, now: end))
    #expect(balance.creditedSeconds == 5_400)
    let finish = lock.addingTimeInterval(10_800)
    #expect(try balance.creditWork(from: end, to: finish, now: finish))
    #expect(!balance.isLocked && !balance.isPlaying)
    #expect(balance.remainingPlaySeconds == 10_800)
    #expect(balance.creditedIntervals.isEmpty)
    try balance.validate()
}

@Test func excessRecoveryDoesNotCarryIntoNextCycle() throws {
    var balance = PlayBalance()
    try balance.start(at: playEpoch)
    let end = playEpoch.addingTimeInterval(36_000)
    #expect(try balance.creditWork(from: playEpoch, to: end, now: end))
    try balance.start(at: end)
    try balance.settle(at: end.addingTimeInterval(10_800))
    #expect(balance.isLocked)
    #expect(balance.creditedSeconds == 0)
}

@Test func allowanceChangesOncePerMondayWeekAndPersists() throws {
    var balance = PlayBalance()
    try balance.changeAllowance(to: 240, at: playEpoch, calendar: playCalendar)
    #expect(balance.allowanceMinutes == 240)
    #expect(throws: PlayBalanceError.self) { try balance.changeAllowance(to: 300, at: playEpoch.addingTimeInterval(60), calendar: playCalendar) }
    var restored = try JSONDecoder().decode(PlayBalance.self, from: JSONEncoder().encode(balance))
    #expect(!restored.mayChangeAllowance(at: playEpoch.addingTimeInterval(60), calendar: playCalendar))
    try restored.changeAllowance(to: 300, at: playEpoch.addingTimeInterval(7 * 86_400), calendar: playCalendar)
    #expect(restored.allowanceMinutes == 300)
    #expect(!restored.mayChangeAllowance(at: playEpoch.addingTimeInterval(-1), calendar: playCalendar))
}

@Test func changingAnActiveAllowanceCannotBypassRecovery() throws {
    var balance = PlayBalance()
    try balance.start(at: playEpoch)
    try balance.changeAllowance(to: 300, at: playEpoch.addingTimeInterval(10_800), calendar: playCalendar)
    #expect(balance.isLocked)
    #expect(balance.allowanceMinutes == 180)
    #expect(balance.pendingAllowanceMinutes == 300)
    let end = playEpoch.addingTimeInterval(21_600)
    #expect(try balance.creditWork(from: playEpoch.addingTimeInterval(10_800), to: end, now: end))
    #expect(balance.allowanceMinutes == 300)
    #expect(balance.pendingAllowanceMinutes == nil)
    #expect(!balance.mayChangeAllowance(at: end, calendar: playCalendar))
}

@Test(arguments: [0.0, -60.0])
func zeroElapsedOrRollbackPauseStillQueuesAllowanceAfterRelaunch(pauseOffset: Double) throws {
    var balance = PlayBalance()
    try balance.start(at: playEpoch)
    try balance.pause(at: playEpoch.addingTimeInterval(pauseOffset))
    #expect(balance.playedSeconds == 0)
    var restored = try JSONDecoder().decode(PlayBalance.self, from: JSONEncoder().encode(balance))
    try restored.changeAllowance(to: 300, at: playEpoch.addingTimeInterval(60), calendar: playCalendar)
    #expect(restored.allowanceMinutes == 180)
    #expect(restored.pendingAllowanceMinutes == 300)
    #expect(restored.cycleStartedAt == playEpoch)
}

@Test func invalidClocksDurationsAndWorkAreRejected() throws {
    var balance = PlayBalance()
    #expect(throws: PlayBalanceError.self) { try balance.start(at: Date(timeIntervalSinceReferenceDate: .nan)) }
    #expect(throws: PlayBalanceError.self) { try balance.changeAllowance(to: Int.max, at: playEpoch, calendar: playCalendar) }
    #expect(throws: PlayBalanceError.self) { try balance.creditWork(from: playEpoch, to: playEpoch.addingTimeInterval(60), now: playEpoch) }
    #expect(throws: PlayBalanceError.self) { try balance.creditWork(from: playEpoch, to: playEpoch.addingTimeInterval(-1), now: playEpoch) }
    try balance.start(at: playEpoch)
    #expect(balance.snapshot(at: playEpoch.addingTimeInterval(-60)).playedSeconds == 0)
    try balance.pause(at: playEpoch.addingTimeInterval(-60))
    #expect(balance.playedSeconds == 0)
}

@Test func legacyStateWithoutPlayBalanceStillDecodes() throws {
    let state = AppState(plan: .sample)
    var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(state)) as? [String: Any])
    json.removeValue(forKey: "playBalance")
    let restored = try JSONDecoder().decode(AppState.self, from: JSONSerialization.data(withJSONObject: json))
    #expect(restored == state)
    #expect(restored.playBalance == nil)
}

@Test(arguments: ["allowanceMinutes", "playedSeconds", "pendingAllowanceMinutes", "creditedIntervals"])
func corruptPersistedPlayBalanceIsPreservedAndBlocksOverwrite(field: String) throws {
    let directory = URL.temporaryDirectory.appendingPathComponent("lockin-play-test-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("state.json")
    let store = StateStore(url: url)
    let valid = AppState(plan: .sample, playBalance: PlayBalance())
    try store.save(valid)
    var json = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    var play = try #require(json["playBalance"] as? [String: Any])
    switch field {
    case "allowanceMinutes": play[field] = Int.max
    case "playedSeconds": play[field] = -1
    case "pendingAllowanceMinutes": play[field] = 120
    default: play[field] = [["start": 0, "end": 60]] // Work without a recovery lock.
    }
    json["playBalance"] = play
    let damaged = try JSONSerialization.data(withJSONObject: json)
    try damaged.write(to: url)
    #expect(throws: StateStoreError.self) { try store.load() }
    #expect(throws: StateStoreError.self) { try store.save(valid) }
    #expect(try Data(contentsOf: url) == damaged)
}
