# Imported Swift skill inventory

Inventory recorded **2026-11-30**, when the repository baseline imported these local guidance files. These are development references, not runtime dependencies or code executed by the application. Their upstream repositories were checked on the inventory date; no exact upstream revision was recorded in the baseline, so the committed files in this repository are the authoritative snapshot. Do not imply a pinned upstream commit that was not captured.

| Local skill | Upstream | License and retained notice | Use |
| --- | --- | --- | --- |
| `.agents/skills/swiftui-expert-skill` | [AvdLee/SwiftUI-Agent-Skill](https://github.com/AvdLee/SwiftUI-Agent-Skill) | MIT, © 2026 Antoine van der Lee; [local license](../.agents/skills/swiftui-expert-skill/LICENSE) | SwiftUI state, view structure, layout, accessibility, platform availability, performance and profiling |
| `.agents/skills/swift-concurrency` | [AvdLee/Swift-Concurrency-Agent-Skill](https://github.com/AvdLee/Swift-Concurrency-Agent-Skill) | MIT, © 2026 Antoine van der Lee; [local license](../.agents/skills/swift-concurrency/LICENSE) | Swift 6 actors, isolation, Sendable, async/await, task lifetime and concurrency migration |

For future updates, record the upstream commit/release and update date in the change, retain copyright/license files, review the changed guidance, and run relevant project checks. Skill guidance never overrides explicit project requirements, imported-plan privacy, or the rule that Markdown is data. Newer SDK examples require availability guards or a supported fallback for macOS 14 / iOS 17. Liquid Glass is not an implicit product requirement.

The delivery baseline used the SwiftUI skill to check shared-source/platform boundaries; it did not add SwiftUI feature code. XcodeGen 2.48.0 is an optional project-generation tool under its [own MIT license](https://github.com/yonaskolb/XcodeGen/blob/2.48.0/LICENSE), not an imported skill or app runtime dependency.
