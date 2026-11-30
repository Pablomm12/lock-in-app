import Testing
@testable import LockInCore

@Test func parsesDatedWeekHeadingsAndCheckboxStates() {
    let plan = PlanParser.parse("""
    # Practice roadmap
    ### W1 — Nov 13–19, 2001
    - [ ] #agentic Build a fictional assistant
    - [X] #security Review a sample threat model
    ### W2 (2001-11-20 → 2001-11-26)
    - [x] #sysdesign Sketch a queue
    """)
    #expect(plan.title == "Practice roadmap")
    #expect(plan.weeks == [1, 2])
    #expect(plan.tasks.map(\.track) == [.agentic, .security, .sysdesign])
    #expect(plan.tasks.map(\.sourceCompleted) == [false, true, true])
    #expect(plan.tasks.map(\.title) == ["Build a fictional assistant", "Review a sample threat model", "Sketch a queue"])
}

@Test(arguments: [
    ("agentic", Track.agentic), ("security", .security), ("sysdesign", .sysdesign),
    ("go", .go), ("opensource", .go), ("oss", .go), ("git", .go),
    ("career", .career), ("portfolio", .career), ("job", .career), ("freelance", .career)
])
func mapsPrimaryTagsAndAliases(tag: String, track: Track) {
    let plan = PlanParser.parse("### W1\n- [ ] #\(tag.uppercased()) Practice")
    #expect(plan.tasks.count == 1)
    #expect(plan.tasks.first?.track == track)
    #expect(plan.tasks.first?.title == "Practice")
}

@Test func handlesCRLFCarriageReturnsAndBulletVariants() {
    let plan = PlanParser.parse("# Starter\r\n### W1: Explore\r\n* [X] #go Build\r\n  + [ ] #career Write\r### W2\r- [x] #oss Review\r")
    #expect(plan.tasks.map(\.title) == ["Build", "Write", "Review"])
    #expect(plan.tasks.map(\.week) == [1, 1, 2])
    #expect(plan.tasks.map(\.sourceCompleted) == [true, false, true])
}

@Test func skipsUnknownAndSideTrackTasksAndChoosesFirstRecognizedTag() {
    let plan = PlanParser.parse("""
    ### W1
    - [ ] #unknown Skip this
    - [ ] #lockin Side project
    - [ ] #go #LOCKIN Mixed side project
    - [ ] #unknown #security #go Practice policy #misc
    - [ ] #career #portfolio Practice story
    - [ ] #go #oss
    - [ ] Untagged
    """)
    #expect(plan.tasks.map(\.title) == ["Practice policy", "Practice story"])
    #expect(plan.tasks.map(\.track) == [.security, .career])
}

@Test func rendersWikiLinksAndProtectsLiteralTags() {
    let plan = PlanParser.parse("""
    # [[Starter|Practice plan]]
    ### W1
    - [ ] #go Read [[Queues]] and [[Notes/Topic#Details|the guide]] with `#security` and https://example.invalid/#career
    - [ ] #career Read [[#security]]
    - [ ] `#go` This is untagged
    - [ ] [[#go|A link]] This is untagged
    """)
    #expect(plan.title == "Practice plan")
    #expect(plan.tasks.count == 2)
    #expect(plan.tasks[0].title == "Read Queues and the guide with `#security` and https://example.invalid/#career")
    #expect(plan.tasks[0].track == .go)
    #expect(plan.tasks[1].title == "Read #security")
    #expect(plan.tasks[1].track == .career)
}

@Test func skipsFencesWithoutChangingWeekOrTitle() {
    let plan = PlanParser.parse("""
    ````markdown
    # Hidden title
    ### W8
    - [ ] #go Hidden
    ```
    - [ ] #go Still hidden
    ````
    # Visible title
    ### W1
    ~~~md
    ### W9
    - [ ] #career Hidden too
    ~~~~
    - [ ] #go Visible
    ```
    - [ ] #security Unclosed fence
    """)
    #expect(plan.title == "Visible title")
    #expect(plan.tasks.map(\.title) == ["Visible"])
    #expect(plan.weeks == [1])
}

@Test func limitsTasksToWeekSectionsAndRetainsDeeperSubheadings() {
    let plan = PlanParser.parse("""
    - [ ] #go Before week
    ### W1
    #### Resources
    - [ ] #go Included
    ### Other notes
    - [ ] #go Outside
    ### W2
    - [ ] #go Second week
    ## Appendix
    - [ ] #go Outside again
    """)
    #expect(plan.tasks.map(\.title) == ["Included", "Second week"])
    #expect(plan.tasks.map(\.week) == [1, 2])
}

@Test func ignoresMalformedWeeksAndCheckboxesWithoutThrowing() {
    let plan = PlanParser.parse("""
    ### W0
    - [ ] #go Invalid week
    ### W999999999999999999999999999
    - [ ] #go Overflow week
    ### W2oops
    - [ ] #go Invalid boundary
    ### w3 ###
    - [] #go Invalid checkbox
    - [y] #go Invalid marker
    - [x]#go Missing space
    - [ ] #go
    - [ ] #gopher Unknown prefix
    - [ ] #go Valid
    """)
    #expect(plan.title == "Study Plan")
    #expect(plan.tasks.map(\.title) == ["Valid"])
    #expect(plan.weeks == [3])
    #expect(PlanParser.parse("").tasks.isEmpty)
}

@Test func preservesIDsAcrossCompletionTogglesAndUnrelatedInsertions() {
    let original = PlanParser.parse("""
    # Original name
    ### W1 — 1999-01-01
    - [ ] #go Practice
    - [x] #go Practice
    - [ ] #career Story
    ### W2
    - [ ] #go Practice
    """)
    let changed = PlanParser.parse("""
    # Changed name
    ### W1 — 2099-01-01
    - [ ] #security Unrelated insertion
    - [X] #oss Practice
    - [ ] #unknown Skipped insertion
    - [ ] #git Practice
    - [ ] #portfolio Story
    ### W2
    - [x] #go Practice
    """)
    #expect(changed.tasks.dropFirst().map(\.id) == original.tasks.map(\.id))
    #expect(Set(original.tasks.map(\.id)).count == 4)
    #expect(PlanParser.parse("### W1\n- [ ] #career Story\n- [ ] #go Practice\n- [ ] #go Practice").tasks.map(\.id)
        == [original.tasks[2].id, original.tasks[0].id, original.tasks[1].id])
}

@Test func normalizesUnicodeAndWhitespaceForIdentity() {
    let first = PlanParser.parse("### W1\n- [ ] #go Café   🧪 [[Guide|résumé]]")
    let second = PlanParser.parse("### W1\n- [X] #go Cafe\u{301}\t🧪 re\u{301}sume\u{301}")
    #expect(first.tasks.first?.id == second.tasks.first?.id)
    #expect(first.tasks.first?.title == "Café 🧪 résumé")
}

@Test func contentChangesProduceNewIDsAndDuplicateTitlesAreRetained() {
    let plan = PlanParser.parse("""
    ### W1
    - [ ] #go Repeat
    - [ ] #go Repeat
    - [ ] #career Repeat
    - [ ] #go Repeat!
    ### W2
    - [ ] #go Repeat
    """)
    #expect(plan.tasks.count == 5)
    #expect(Set(plan.tasks.map(\.id)).count == 5)
    #expect(plan == PlanParser.parse("### W1\n- [ ] #go Repeat\n- [ ] #go Repeat\n- [ ] #career Repeat\n- [ ] #go Repeat!\n### W2\n- [ ] #go Repeat"))
}

@Test func sampleIsDeterministicAndCoversAllFiveTracksInTwoWeeks() {
    let sample = StudyPlan.sample
    #expect(sample == StudyPlan.sample)
    #expect(sample.weeks == [1, 2])
    #expect(sample.tasks.count == 10)
    #expect(sample.tasks.allSatisfy { !$0.sourceCompleted })
    #expect(Set(sample.tasks.map(\.id)).count == 10)
    for week in sample.weeks {
        #expect(Set(sample.tasks.filter { $0.week == week }.map(\.track)) == Set(Track.allCases))
    }
}
