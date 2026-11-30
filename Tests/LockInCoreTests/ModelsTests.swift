import Testing
@testable import LockInCore

@Test func planWeeksAreOrderedAndUnique() {
    let plan = StudyPlan(title: "A fresh start", tasks: [
        PlanTask(id: "a", title: "Build", track: .go, week: 2),
        PlanTask(id: "b", title: "Read", track: .security, week: 1)
    ])
    #expect(plan.weeks == [1, 2])
}
