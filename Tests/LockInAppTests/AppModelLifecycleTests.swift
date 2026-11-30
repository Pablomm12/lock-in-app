import Foundation
import Testing
import LockInCore
@testable import LockInApp

@Suite @MainActor
struct AppModelLifecycleTests {
    @Test func missingStateAndFocusStartNormallyWithoutEagerWrites() throws {
        try withModelFixture { fixture in
            let model = fixture.makeModel()
            #expect(!model.storageBlocked)
            #expect(model.issue == nil)
            #expect(model.state.plan == StudyPlan.sample)
            #expect(!model.focus.hasStarted)
            #expect(!FileManager.default.fileExists(atPath: fixture.stateURL.path))
            #expect(!FileManager.default.fileExists(atPath: fixture.focusURL.path))
        }
    }

    @Test func missingFocusSidecarKeepsSavedStateAndAllowsLogging() throws {
        try withModelFixture { fixture in
            try fixture.seed()
            let model = fixture.makeModel()
            #expect(!model.storageBlocked)
            #expect(model.state == fixture.syntheticState())
            #expect(model.logStudy(track: .career, taskID: nil, minutes: 10, note: "Synthetic reflection"))
            #expect(try fixture.savedState() == model.state)
            #expect(!FileManager.default.fileExists(atPath: fixture.focusURL.path))
        }
    }

    @Test func importKeepsHistoryMatchingCheckmarksAndGoalAcrossRelaunch() throws {
        try withModelFixture { fixture in
            var initial = fixture.syntheticState()
            initial.completedTaskIDs = ["local-task", "later-task"]
            initial.selectedWeek = 2
            initial.checkIns = [CheckIn(taskID: "later-task", track: .sysdesign, date: fixture.clock.date, minutes: 20, note: "Synthetic history")]
            try fixture.seed(initial)
            let replacement = StudyPlan(title: "Another synthetic plan", tasks: [
                PlanTask(id: "new-task", title: "Build a tiny demo", track: .agentic, week: 7),
                PlanTask(id: "local-task", title: "Explore a small service", track: .go, week: 3)
            ])
            let model = fixture.makeModel()
            #expect(model.importPlan(replacement))
            #expect(model.state.plan == replacement)
            #expect(model.state.selectedWeek == 3)
            #expect(model.state.completedTaskIDs == ["local-task"])
            #expect(model.state.checkIns == initial.checkIns)
            #expect(model.state.weeklyGoalMinutes == 180)
            #expect(try fixture.savedState() == model.state)
            #expect(fixture.makeModel().state == model.state)
        }
    }

    @Test func emptyImportRejectsWithoutChangingMemoryOrSavedBytes() throws {
        try withModelFixture { fixture in
            try fixture.seed()
            let bytes = try Data(contentsOf: fixture.stateURL)
            let model = fixture.makeModel()
            let before = model.state
            #expect(!model.importPlan(StudyPlan(title: "Empty synthetic import", tasks: [])))
            #expect(model.state == before)
            #expect(model.issue != nil)
            #expect(model.notice == nil)
            #expect(!model.storageBlocked)
            #expect(try Data(contentsOf: fixture.stateURL) == bytes)
        }
    }

    @Test func localCheckmarksPersistWhileSourceCompletionIsReadOnly() throws {
        try withModelFixture { fixture in
            try fixture.seed()
            let model = fixture.makeModel()
            let local = try #require(model.state.plan.tasks.first { !$0.sourceCompleted })
            let source = try #require(model.state.plan.tasks.first { $0.sourceCompleted })
            model.toggleTask(local)
            #expect(model.isCompleted(local))
            #expect(model.summary.completedCount == 2)
            #expect(try fixture.savedState().completedTaskIDs == [local.id])
            let bytes = try Data(contentsOf: fixture.stateURL)
            model.toggleTask(source)
            #expect(model.isCompleted(source))
            #expect(!model.state.completedTaskIDs.contains(source.id))
            #expect(try Data(contentsOf: fixture.stateURL) == bytes)
            let relaunched = fixture.makeModel()
            #expect(relaunched.isCompleted(local))
            #expect(relaunched.isCompleted(source))
            relaunched.toggleTask(local)
            #expect(!fixture.makeModel().isCompleted(local))
            #expect(fixture.makeModel().isCompleted(source))
        }
    }

    @Test(arguments: [Int.min, -1, 0, 481, Int.max])
    func invalidManualDurationHasNoSideEffects(minutes: Int) throws {
        try withModelFixture { fixture in
            try fixture.seed()
            let model = fixture.makeModel()
            let before = model.state
            let bytes = try Data(contentsOf: fixture.stateURL)
            #expect(!model.logStudy(track: .go, taskID: nil, minutes: minutes, note: "Synthetic invalid input"))
            #expect(model.state == before)
            #expect(model.issue != nil)
            #expect(model.notice == nil)
            #expect(!model.storageBlocked)
            #expect(try Data(contentsOf: fixture.stateURL) == bytes)
        }
    }

    @Test(arguments: [1, 480])
    func manualDurationEndpointsPersist(minutes: Int) throws {
        try withModelFixture { fixture in
            try fixture.seed()
            let model = fixture.makeModel()
            #expect(model.logStudy(track: .security, taskID: nil, minutes: minutes, note: "Synthetic boundary"))
            #expect(model.state.checkIns.last?.minutes == minutes)
            #expect(fixture.makeModel().state == model.state)
        }
    }

    @Test func manualLogUsesInjectedTimeAndCalendarForPersistenceAndSummary() throws {
        try withModelFixture { fixture in
            var initial = fixture.syntheticState()
            let yesterday = try #require(fixture.calendar.date(byAdding: .day, value: -1, to: fixture.clock.date))
            initial.checkIns = [CheckIn(track: .career, date: yesterday, minutes: 10)]
            try fixture.seed(initial)
            let model = fixture.makeModel()
            let note = String(repeating: "a", count: 2_001)
            #expect(model.logStudy(track: .go, taskID: "local-task", minutes: 30, note: note))
            let log = try #require(model.state.checkIns.last)
            #expect(log.date == fixture.clock.date)
            #expect(log.track == .go)
            #expect(log.taskID == "local-task")
            #expect(log.note == String(repeating: "a", count: 2_000))
            #expect(model.summary.weeklyMinutes == 30)
            #expect(model.summary.streak == 2)
            #expect(model.summary.totalXP == 60)
            #expect(model.history.first?.id == log.id)
            #expect(model.recentDays.count == 7)
            #expect(model.recentDays.last?.minutes == 30)
            #expect(model.recentDays.dropLast().last?.minutes == 10)
            #expect(try fixture.savedState() == model.state)
            #expect(fixture.makeModel().summary == model.summary)
        }
    }

    @Test func focusSurvivesPauseResumeAndRelaunchThenLogsExactlyOnce() throws {
        try withModelFixture { fixture in
            try fixture.seed()
            let model = fixture.makeModel()
            let task = try #require(model.state.plan.tasks.first)
            model.configureFocus(duration: 15)
            model.focusOn(task)
            let sessionID = model.focus.id
            model.toggleFocus()
            #expect(model.focus.session.isRunning)
            #expect(model.focusSelectionLocked)
            #expect(model.state.checkIns.isEmpty)
            #expect(model.summary.totalXP == 20)

            fixture.clock.advance(60.25)
            let running = fixture.makeModel()
            #expect(running.focus.id == sessionID)
            #expect(running.focus.session.isRunning)
            #expect(running.focus.session.remainingSeconds(at: fixture.clock.date) == 840)
            running.toggleFocus()
            #expect(!running.focus.session.isRunning)
            let paused = running.focus
            running.configureFocus(duration: 45, track: .security, taskID: "source-task", replaceTask: true)
            running.focusOn(running.state.plan.tasks[1])
            #expect(running.focus == paused)

            fixture.clock.advance(10_000)
            let resumed = fixture.makeModel()
            #expect(resumed.focus == paused)
            #expect(resumed.focus.session.remainingSeconds(at: fixture.clock.date) == 840)
            resumed.toggleFocus()
            fixture.clock.advance(839.5)
            resumed.logFinishedFocus()
            #expect(resumed.state.checkIns.isEmpty)
            #expect(!resumed.focus.session.isFinished(at: fixture.clock.date))
            fixture.clock.advance(0.25)
            let finished = fixture.makeModel()
            #expect(finished.focus.session.isFinished(at: fixture.clock.date))
            #expect(finished.state.checkIns.isEmpty)
            let pendingSidecar = try Data(contentsOf: fixture.focusURL)
            finished.logFinishedFocus()
            finished.logFinishedFocus()
            #expect(finished.focusWasLogged)
            #expect(finished.state.checkIns.count == 1)
            let log = try #require(finished.state.checkIns.first)
            #expect(log.id == sessionID)
            #expect(log.minutes == 15)
            #expect(log.track == task.track)
            #expect(log.taskID == task.id)
            #expect(log.date == fixture.clock.date)
            #expect(finished.summary.totalXP == 35)
            #expect(try fixture.savedState().checkIns == [log])

            let relaunched = fixture.makeModel()
            relaunched.logFinishedFocus()
            relaunched.toggleFocus()
            #expect(relaunched.focusWasLogged)
            #expect(relaunched.state.checkIns == [log])
            #expect(!relaunched.focus.session.isRunning)
            // An older timer sidecar must not duplicate an already committed UUID.
            try pendingSidecar.write(to: fixture.focusURL, options: .atomic)
            let replayed = fixture.makeModel()
            replayed.logFinishedFocus()
            #expect(replayed.focusWasLogged)
            #expect(replayed.state.checkIns == [log])
        }
    }

    @Test func focusResetOnlyDiscardsTimerAndKeepsItsConfiguration() throws {
        try withModelFixture { fixture in
            var initial = fixture.syntheticState()
            initial.completedTaskIDs = ["local-task"]
            initial.checkIns = [CheckIn(track: .go, date: fixture.clock.date, minutes: 12)]
            try fixture.seed(initial)
            let model = fixture.makeModel()
            model.configureFocus(duration: 45, track: .go, taskID: "local-task", replaceTask: true)
            model.toggleFocus()
            fixture.clock.advance(75)
            let discardedID = model.focus.id
            model.resetFocus()
            #expect(model.focus.id != discardedID)
            #expect(!model.focus.hasStarted)
            #expect(!model.focus.session.isRunning)
            #expect(model.focus.duration == 45)
            #expect(model.focus.track == .go)
            #expect(model.focus.taskID == "local-task")
            #expect(model.focus.session.remainingSeconds(at: fixture.clock.date) == 2_700)
            #expect(model.state == initial)
            #expect(fixture.makeModel().focus == model.focus)
            #expect(try fixture.savedState() == initial)
        }
    }

    @Test func progressResetKeepsPlanSourceCompletionWeekAndGoal() throws {
        try withModelFixture { fixture in
            var initial = fixture.syntheticState()
            initial.selectedWeek = 2
            initial.completedTaskIDs = ["local-task", "later-task"]
            initial.checkIns = [CheckIn(track: .go, date: fixture.clock.date, minutes: 25)]
            try fixture.seed(initial)
            let model = fixture.makeModel()
            model.configureFocus(duration: 60, track: .security)
            model.toggleFocus()
            let discardedID = model.focus.id
            model.resetProgress()
            #expect(model.state.plan == initial.plan)
            #expect(model.state.selectedWeek == 2)
            #expect(model.state.weeklyGoalMinutes == 180)
            #expect(model.state.completedTaskIDs.isEmpty)
            #expect(model.state.checkIns.isEmpty)
            #expect(model.summary.completedCount == 1)
            #expect(model.summary.totalXP == 20)
            #expect(model.focus.id != discardedID)
            #expect(!model.focus.hasStarted)
            #expect(model.focus.duration == 25)
            #expect(fixture.makeModel().state == model.state)
            #expect(fixture.makeModel().focus == model.focus)
        }
    }

    @Test func exportRoundTripsTheCurrentStateWithoutChangingStorage() throws {
        try withModelFixture { fixture in
            var initial = fixture.syntheticState()
            initial.completedTaskIDs = ["local-task"]
            initial.checkIns = [CheckIn(taskID: "local-task", track: .go, date: fixture.clock.date, minutes: 20, note: "Synthetic export")]
            try fixture.seed(initial)
            let model = fixture.makeModel()
            let bytes = try Data(contentsOf: fixture.stateURL)
            let exported = try #require(model.exportData())
            #expect(try JSONDecoder().decode(AppState.self, from: exported) == initial)
            #expect(try Data(contentsOf: fixture.stateURL) == bytes)
            #expect(!FileManager.default.fileExists(atPath: fixture.focusURL.path))
        }
    }
}
