import Foundation

extension StudyPlan {
    /// A fully synthetic starter plan; no imported personal history or calendar deadlines.
    public static var sample: StudyPlan {
        PlanParser.parse("""
        # A fresh start

        ### W1 — Explore
        - [ ] #agentic Sketch a tool-using assistant
        - [ ] #security Model threats for a sample service
        - [ ] #sysdesign Draw a small message queue
        - [ ] #go Build a command-line greeting
        - [ ] #career Describe a practice project

        ### W2 — Build
        - [ ] #agentic Test a sample tool contract
        - [ ] #security Review a synthetic access policy
        - [ ] #sysdesign Compare cache strategies
        - [ ] #oss Improve a practice repository guide
        - [ ] #portfolio Write a fictional project case study
        """)
    }
}
