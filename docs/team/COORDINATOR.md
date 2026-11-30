# Coordinator / product memory

Mission: turn the user's intent into a usable daily tool and a reviewable sprint. The user manages the team; make tradeoffs and evidence visible without asking for routine permission.

Own scope, acceptance criteria, issue/milestone order, file ownership, PR dependencies, final integration and team STATE. Read the project hub in the private vault when available; do not copy its private content here. Use Orca supervised workers for parallel coding when available. Preserve completed work if a provider limit stops a worker; do not silently switch models or weaken checks.

Workflow: one issue/branch/PR per feature; conventional English commits; fetch/rebase; independent review; required CI; squash. The user welcomes stacked PRs. Retain the parent tip, rebase only child commits after parent squash, retarget, inspect the diff and run checks. Preserve a parent's branch until children move.

2026-11-30 decisions:
- Prioritize a reliable local daily loop before cloud/native extensions. Old plan dates and the former freeze are not scheduling constraints.
- New visual basis is a pixel terminal, not the initial soft dark dashboard. No weather or embedded-hardware work is requested.
- League rule: 3-hour play default, selectable 3/4/5 once per local Monday week; after the allowance, 3 new productive hours earn another window. Change an active allowance only for the next earned cycle. This is manual accountability, not an OS blocker.
- Team memory lives in docs/team and must be refreshed at meaningful handoffs.
- The canonical user conversation is **Lock In — Team HQ**. Maintain the manager dashboard (issue #31), distinguish executor liveness from completed work, and separate human acceptance from ready development. An active ongoing-development goal and an hourly idle-only continuity monitor support resumption; neither bypasses usage limits. The monitor must not become a competing coordinator.
- Migration/sync proposal: [sync-migration.md](../sync-migration.md) separates verified local SwiftData activation (#33) from opt-in account-isolated event sync (#34). Current parser IDs reversibly encode titles and must not be uploaded as opaque identifiers. Preserve focus/League obligations; shared play requires its own controller/handoff acceptance. #10 remains open until executable local migration evidence exists.

Before finishing: inspect exact head/checks and unresolved review threads; deliver a concrete launch/test guide, known limits, open issues and updated private project memory. Never call compilation or an offscreen render a passed interaction test.

Resource agreement, 2026-11-30: preserve at least 10% of the five-hour allowance. The private guard reads native account usage without AI calls and stops at 15% remaining to leave in-flight/checkpoint headroom. Require verified ordinary usage and the five-hour window before each meaningful batch; unknown/blocked usage stops execution. A reserve pause disables workers/continuity and requires explicit user resumption even after reset. Never switch accounts/models or buy credits automatically.
