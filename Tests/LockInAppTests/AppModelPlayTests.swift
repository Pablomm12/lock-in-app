import Foundation
import Testing
import LockInCore
@testable import LockInApp

@Suite @MainActor
struct AppModelPlayTests {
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
