import Foundation
import Testing
@testable import LockInCore

private let focusStart = Date(timeIntervalSinceReferenceDate: 100_000)

@Test func focusDefaultsToTwentyFiveMinutesWithoutStarting() {
    let session = FocusSession()
    #expect(!session.isRunning)
    #expect(!session.isFinished(at: focusStart))
    #expect(session.remainingSeconds(at: focusStart) == 1_500)
    #expect(session.elapsedMinutes(at: focusStart) == 0)
}

@Test func focusCompletesAcrossSleepWithoutTicksAndCannotRestart() {
    var session = FocusSession()
    session.start(at: focusStart)
    #expect(session.isRunning)
    #expect(session.remainingSeconds(at: focusStart.addingTimeInterval(1_499.5)) == 1)
    #expect(!session.isFinished(at: focusStart.addingTimeInterval(1_499.5)))
    #expect(session.elapsedMinutes(at: focusStart.addingTimeInterval(1_499.5)) == 24)
    let afterSleep = focusStart.addingTimeInterval(10_000)
    #expect(session.remainingSeconds(at: afterSleep) == 0)
    #expect(session.isFinished(at: afterSleep))
    #expect(session.elapsedMinutes(at: afterSleep) == 25)
    session.start(at: afterSleep)
    #expect(session.isFinished(at: afterSleep))
    session.pause(at: afterSleep)
    #expect(!session.isRunning)
    session.start(at: afterSleep)
    #expect(!session.isRunning)
    #expect(session.isFinished(at: focusStart))
    session.reset()
    #expect(session.remainingSeconds(at: afterSleep) == 1_500)
    #expect(!session.isRunning)
    session.start(at: afterSleep)
    #expect(session.isRunning)
    #expect(!session.isFinished(at: afterSleep))
}

@Test func focusPauseAndResumeExcludePausedTimeAndKeepFractions() {
    var session = FocusSession(durationMinutes: 2)
    session.start(at: focusStart)
    session.pause(at: focusStart.addingTimeInterval(30.25))
    #expect(!session.isRunning)
    #expect(session.remainingSeconds(at: focusStart.addingTimeInterval(1_000)) == 90)
    session.pause(at: focusStart.addingTimeInterval(1_000))
    session.start(at: focusStart.addingTimeInterval(1_000))
    #expect(session.remainingSeconds(at: focusStart.addingTimeInterval(1_029.5)) == 61)
    #expect(session.elapsedMinutes(at: focusStart.addingTimeInterval(1_029.5)) == 0)
    #expect(session.elapsedMinutes(at: focusStart.addingTimeInterval(1_029.75)) == 1)
    #expect(!session.isFinished(at: focusStart.addingTimeInterval(1_089.5)))
    #expect(session.isFinished(at: focusStart.addingTimeInterval(1_089.75)))
    #expect(session.elapsedMinutes(at: focusStart.addingTimeInterval(1_089.75)) == 2)
}

@Test func repeatedStartDoesNotMoveDeadlineAndResetRestoresDuration() {
    var session = FocusSession(durationMinutes: 1)
    session.pause(at: focusStart)
    session.start(at: focusStart)
    session.start(at: focusStart.addingTimeInterval(20))
    #expect(session.remainingSeconds(at: focusStart.addingTimeInterval(20)) == 40)
    session.reset()
    #expect(!session.isRunning)
    #expect(!session.isFinished(at: focusStart))
    #expect(session.remainingSeconds(at: focusStart) == 60)
    #expect(session.elapsedMinutes(at: focusStart) == 0)
}

@Test(arguments: [Int.min, -25, -1, 0])
func nonpositiveFocusDurationsAreFinishedWithoutRunning(minutes: Int) {
    var session = FocusSession(durationMinutes: minutes)
    session.start(at: focusStart)
    #expect(!session.isRunning)
    #expect(session.remainingSeconds(at: focusStart) == 0)
    #expect(session.elapsedMinutes(at: focusStart) == 0)
    #expect(session.isFinished(at: focusStart))
    session.reset()
    #expect(session.isFinished(at: focusStart))
}

@Test func extremeFocusDurationCannotOverflowIntegerConversions() {
    var session = FocusSession(durationMinutes: Int.max)
    let maximumMinutes = Int.max / 60
    #expect(session.remainingSeconds(at: focusStart) == maximumMinutes * 60)
    session.start(at: focusStart)
    #expect(session.remainingSeconds(at: focusStart.addingTimeInterval(-1_000)) == maximumMinutes * 60)
    let farFuture = Date(timeIntervalSinceReferenceDate: 1e30)
    #expect(session.remainingSeconds(at: farFuture) == 0)
    #expect(session.elapsedMinutes(at: farFuture) == maximumMinutes)
    #expect(session.isFinished(at: farFuture))
}

@Test func clockRollbackCannotAddTimeOrNegativeElapsedMinutes() {
    var session = FocusSession(durationMinutes: 2)
    session.start(at: focusStart)
    let beforeStart = focusStart.addingTimeInterval(-1_000)
    #expect(session.remainingSeconds(at: beforeStart) == 120)
    #expect(session.elapsedMinutes(at: beforeStart) == 0)
    session.pause(at: focusStart.addingTimeInterval(65))
    session.start(at: focusStart.addingTimeInterval(1_000))
    #expect(session.remainingSeconds(at: focusStart) == 55)
    #expect(session.elapsedMinutes(at: focusStart) == 1)
    session.pause(at: focusStart)
    #expect(session.remainingSeconds(at: beforeStart) == 55)
}

@Test(arguments: [Double.nan, Double.infinity, -Double.infinity])
func nonfiniteClockInputsDoNotMutateOrCrash(interval: Double) {
    let invalidDate = Date(timeIntervalSinceReferenceDate: interval)
    var session = FocusSession(durationMinutes: 2)
    session.start(at: invalidDate)
    #expect(!session.isRunning)
    session.start(at: focusStart)
    let running = session
    session.pause(at: invalidDate)
    #expect(session == running)
    #expect(session.remainingSeconds(at: invalidDate) == 120)
    #expect(session.elapsedMinutes(at: invalidDate) == 0)
    #expect(!session.isFinished(at: invalidDate))
}

@Test func unrepresentableDeadlineDoesNotStartSession() {
    var session = FocusSession(durationMinutes: 1)
    session.start(at: Date(timeIntervalSinceReferenceDate: Double.greatestFiniteMagnitude))
    #expect(!session.isRunning)
    #expect(session.remainingSeconds(at: focusStart) == 60)
}

@Test func focusCodablePreservesIdleRunningPausedAndCompletedSessions() throws {
    var session = FocusSession(durationMinutes: 3)
    func roundTrip(_ value: FocusSession) throws -> FocusSession {
        try JSONDecoder().decode(FocusSession.self, from: JSONEncoder().encode(value))
    }
    #expect(try roundTrip(session) == session)
    session.start(at: focusStart)
    var restored = try roundTrip(session)
    #expect(restored == session)
    #expect(restored.isFinished(at: focusStart.addingTimeInterval(180)))
    restored.start(at: focusStart.addingTimeInterval(200))
    #expect(restored.isFinished(at: focusStart.addingTimeInterval(200)))
    session.pause(at: focusStart.addingTimeInterval(60.25))
    restored = try roundTrip(session)
    #expect(restored == session)
    restored.start(at: focusStart.addingTimeInterval(1_000))
    #expect(restored.isFinished(at: focusStart.addingTimeInterval(1_119.75)))
    restored.pause(at: focusStart.addingTimeInterval(1_119.75))
    var completed = try roundTrip(restored)
    completed.start(at: focusStart.addingTimeInterval(2_000))
    #expect(!completed.isRunning)
    #expect(completed.isFinished(at: focusStart))
    #expect(completed.elapsedMinutes(at: focusStart) == 3)
}

@Test(arguments: [
    "{\"durationMinutes\":-1,\"remainingTime\":0}",
    "{\"durationMinutes\":1,\"remainingTime\":-1}",
    "{\"durationMinutes\":1,\"remainingTime\":61}",
    "{\"durationMinutes\":0,\"remainingTime\":0,\"endDate\":0}",
    "{\"durationMinutes\":9223372036854775807,\"remainingTime\":0}"
])
func malformedPersistedFocusIsRejected(json: String) {
    #expect(throws: DecodingError.self) {
        try JSONDecoder().decode(FocusSession.self, from: Data(json.utf8))
    }
}
