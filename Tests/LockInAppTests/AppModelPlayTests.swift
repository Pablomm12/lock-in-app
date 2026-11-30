import Foundation
import Testing
import LockInCore
@testable import LockInApp

@Suite @MainActor
struct AppModelPlayTests {
    @Test func focusResumeAfterClockRollbackDoesNotBlockValidStorageOrOverlapWork() throws {
        try withModelFixture { fixture in
            let model = fixture.makeModel()
            model.toggleFocus()
            fixture.clock.advance(600)
            model.toggleFocus()
            let previousEnd = try #require(model.focus.productiveIntervals?.last?.end)
            fixture.clock.advance(-60)
            model.toggleFocus()
            #expect(!model.storageBlocked)
            #expect(model.focus.session.isRunning)
            #expect(model.focus.productiveStartedAt == previousEnd)
            fixture.clock.advance(900)
            model.logFinishedFocus()
            #expect(!model.storageBlocked)
            #expect(model.state.checkIns.count == 1)
            #expect(fixture.makeModel().state.checkIns.count == 1)
        }
    }

    @Test func mismatchedProductiveDeadlineIsRejectedWithoutPublishingOrCrediting() throws {
        try withModelFixture { fixture in
            let model = fixture.makeModel()
            model.configureFocus(duration: 60)
            model.toggleFocus()
            var mismatched = model.focus
            mismatched.productiveStartedAt = fixture.clock.date.addingTimeInterval(10_800)
            mismatched.productiveDeadline = fixture.clock.date.addingTimeInterval(14_400)
            try fixture.writeFocus(mismatched)
            let original = try Data(contentsOf: fixture.focusURL)
            fixture.clock.advance(14_400)
            let restored = fixture.makeModel()
            #expect(restored.storageBlocked)
            #expect(restored.focus.productiveStartedAt == nil)
            #expect(restored.state.checkIns.isEmpty)
            #expect(try Data(contentsOf: fixture.focusURL) == original)
        }
    }

    @Test func delayedPreLockFocusCannotBeBankedAsNewRecovery() throws {
        try withModelFixture { fixture in
            let model = fixture.makeModel()
            model.configureFocus(duration: 60)
            model.toggleFocus()
            fixture.clock.advance(3_600)
            let completedAt = fixture.clock.date
            model.togglePlay()
            fixture.clock.advance(14_400)
            let restored = fixture.makeModel()
            restored.logFinishedFocus()
            #expect(restored.playSnapshot.isLocked)
            #expect(restored.playSnapshot.creditedSeconds == 0)
            #expect(restored.state.checkIns.first?.date == completedAt)
        }
    }

    @Test func focusPausedAcrossLockCreditsOnlyTheActualPostLockSegments() throws {
        try withModelFixture { fixture in
            let model = fixture.makeModel()
            model.configureFocus(duration: 25)
            model.toggleFocus()
            fixture.clock.advance(600)
            model.toggleFocus() // Ten minutes happened before the play window.
            model.togglePlay()
            fixture.clock.advance(10_800)
            let restored = fixture.makeModel()
            restored.toggleFocus()
            fixture.clock.advance(900)
            restored.logFinishedFocus()
            #expect(restored.state.checkIns.first?.minutes == 25)
            #expect(restored.playSnapshot.creditedSeconds == 900)
            #expect(fixture.makeModel().playSnapshot.creditedSeconds == 900)
        }
    }

    @Test func actualFocusSegmentsSurviveFailedLoggingAndCannotCreditTwice() throws {
        try withModelFixture { fixture in
            let model = fixture.makeModel()
            model.togglePlay()
            fixture.clock.advance(10_800)
            model.configureFocus(duration: 60)
            model.toggleFocus()
            fixture.clock.advance(3_600)
            let completedAt = fixture.clock.date
            let valid = try Data(contentsOf: fixture.stateURL)
            try Data("synthetic corruption".utf8).write(to: fixture.stateURL)
            model.logFinishedFocus()
            #expect(model.storageBlocked)
            try valid.write(to: fixture.stateURL)
            fixture.clock.advance(3_600)
            model.retryStorage()
            model.logFinishedFocus()
            model.logFinishedFocus()
            #expect(model.state.checkIns.count == 1)
            #expect(model.state.checkIns.first?.date == completedAt)
            #expect(model.playSnapshot.creditedSeconds == 3_600)
        }
    }

    @Test func playingPauseAndRelaunchRetainTheSameAllowance() throws {
        try withModelFixture { fixture in
            let model = fixture.makeModel()
            model.togglePlay()
            fixture.clock.advance(600)
            #expect(fixture.makeModel().playSnapshot.remainingPlaySeconds == 10_200)
            model.togglePlay()
            fixture.clock.advance(600)
            #expect(fixture.makeModel().playSnapshot.remainingPlaySeconds == 10_200)
        }
    }

    @Test func newlyLoggedProductiveTimeEarnsRecoveryWithoutPrebanking() throws {
        try withModelFixture { fixture in
            let model = fixture.makeModel()
            model.togglePlay()
            fixture.clock.advance(10_800)
            #expect(model.playSnapshot.isLocked)
            #expect(model.logStudy(track: .career, taskID: nil, minutes: 180, note: "Synthetic previous work"))
            #expect(model.playSnapshot.creditedSeconds == 0)
            fixture.clock.advance(5_400)
            #expect(model.logStudy(track: .go, taskID: nil, minutes: 90, note: "Synthetic new work"))
            #expect(model.playSnapshot.creditedSeconds == 5_400)
            #expect(model.logStudy(track: .security, taskID: nil, minutes: 90, note: "Synthetic overlapping work"))
            #expect(model.playSnapshot.creditedSeconds == 5_400)
            fixture.clock.advance(5_400)
            #expect(model.logStudy(track: .career, taskID: nil, minutes: 90, note: "Synthetic job preparation"))
            #expect(!model.playSnapshot.isLocked)
            #expect(model.playSnapshot.remainingPlaySeconds == 10_800)
            #expect(!fixture.makeModel().playSnapshot.isLocked)
        }
    }

    @Test func progressResetAndTaskCheckmarksDoNotClearPlayRecovery() throws {
        try withModelFixture { fixture in
            let model = fixture.makeModel()
            model.togglePlay()
            fixture.clock.advance(10_800)
            model.toggleTask(try #require(model.state.plan.tasks.first))
            #expect(model.playSnapshot.isLocked)
            model.resetProgress()
            #expect(model.playSnapshot.isLocked)
            #expect(fixture.makeModel().playSnapshot.isLocked)
        }
    }

    @Test func weeklyAllowanceRestrictionSurvivesRelaunch() throws {
        try withModelFixture { fixture in
            let model = fixture.makeModel()
            model.changePlayAllowance(240)
            let restored = fixture.makeModel()
            #expect(restored.playSnapshot.allowanceMinutes == 240)
            #expect(!restored.canChangePlayAllowance)
            restored.changePlayAllowance(300)
            #expect(restored.issue != nil)
            #expect(restored.playSnapshot.allowanceMinutes == 240)
        }
    }
}
