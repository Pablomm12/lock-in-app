# Lock In development team

These files are persistent role memories. They let a new chat resume a role without relying on old conversation history; they do not create permanent autonomous processes or override the user's instructions. The user manages the team. The coordinator plans dependencies and integration.

Main conversation: **Lock In — Team HQ**. Use the [manager guide](MANAGER.md) and [live status dashboard](https://github.com/Pablomm12/lock-in-app/issues/31) to see active work, quota stops, development next steps and human acceptance.

Start a new chat with: **“Read AGENTS.md, docs/team/STATE.md and docs/team/DESIGN.md. Act as the design agent for issue #25.”** Substitute the relevant role and current issue.

| Role | Memory | Responsibility |
| --- | --- | --- |
| Coordinator / product | [COORDINATOR.md](COORDINATOR.md) | Scope, sprint, dependencies, integration and user handoff |
| Design / SwiftUI | [DESIGN.md](DESIGN.md) | Visual system, native views, accessibility and layout |
| Core / Swift | [CORE.md](CORE.md) | Pure domain rules, parsers, progress and timers |
| Data / reliability | [DATA.md](DATA.md) | Persistence, migration, recovery and source adapters |
| Quality | [QUALITY.md](QUALITY.md) | Independent review, regression tests and acceptance |
| Delivery | [DELIVERY.md](DELIVERY.md) | Apple packaging, CI, release evidence and Git flow |

Before work, read this file, the chosen role, [STATE.md](STATE.md), [AGENTS.md](../../AGENTS.md) and the issue/PR's latest state. GitHub and source code win over stale memory. Read only relevant skills/references. Coordinate file ownership before parallel edits.

At handoff, update STATE and the relevant role's dated decisions with: exact branch/PR and tested commit; changed behavior and why; commands/results; blockers; next action. Retain unresolved findings. Never put real study history, private plans/paths, credentials or reference screenshots containing other people's data in these public files. Personal context belongs in the user's private vault.
