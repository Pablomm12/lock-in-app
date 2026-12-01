# Lock In — Team HQ

Use the conversation named **Lock In — Team HQ** for priorities, questions, feedback and requests to the development team. Worker chats are implementation rooms; the user does not need to reconstruct their transcripts. The user manages the team; HQ owns planning, file ownership, dependencies, reviews and integration.

The [manager dashboard](https://github.com/Pablomm12/lock-in-app/issues/31) is the current report. [STATE.md](STATE.md) records durable engineering state; [the role index](README.md) restores context in new chats. Verify timestamps and live source before trusting an older note. Keep #31 open as the continuing dashboard.

## What HQ reports

- Last-verified executors: working, completed, waiting on review/CI, provider-stopped or blocked on a specific host/user action.
- Actual merged commit, reviewed PR/head, test/build evidence and the limits of that evidence.
- The next ready development task, its owner and dependency gates.
- Human-only setup/acceptance separately from work the team can continue.
- Actual stops and pending resumption; a configured monitor or queued request is not proof execution occurred.

## Continued development and resource policy

The user authorizes sustained development and polish under the agreed native design, League rules and ordered backlog. HQ continues ordinary authorized Orca work, uses scoped workers when authorized and makes progress while human acceptance waits. Preserve one ticket/branch/PR, conventional commits, fetch/rebase, independent review, required checks and squash discipline.

The saved Goal control is still paused: the control API cannot resume it while an active writer is present. This does not withdraw authorization for ordinary Orca work and must not be presented as active automatic Goal turns. Keep Goal-control state separate from the last-verified agent state.

The private availability watcher and hourly idle-only monitor are enabled under the latest policy. The precheck works under a minimal PATH and skips a busy HQ; successful scheduled continuation is still unobserved. The monitor may inspect status and request continuation in the existing HQ context; it must not become a competing coding coordinator or merge independently. Actual run history and executor inspection establish liveness, not configuration alone. Host/Orca availability is required; continuous execution is not guaranteed.

The user removed the previous custom reserve. Use the canonical private availability guard before meaningful batches, honoring actual provider failures, unknown availability and any newer user pause. Do not introduce an additional percentage cutoff or automatically buy credits, switch accounts/models or bypass provider limits. Keep usage values, reset details, private settings/identifiers and local paths out of public reports. Preserve checkpoints and state the actual reason when execution stops; never claim a stopped worker is running or silently relaunch against an unchanged failure.

## Human acceptance and phone testing

The team owns source, synthetic tests, independent review, CI, reproducible builds and technical follow-up. The user validates personal fit: real-plan workflow, tone/design, League behavior and daily usefulness. [#22](https://github.com/Pablomm12/lock-in-app/issues/22) tracks live Mac/iPhone dialogs, keyboard/VoiceOver, text scaling and signed sandbox/device checks; keep it open until runtime evidence is accepted. Compilation and offscreen renders are not interaction acceptance.

Use [PHONE-TESTING.md](../PHONE-TESTING.md) for the physical-phone path: open the project with **LockIn-iOS**, select the intended **Team** and **phone**, complete Trust/Developer Mode or a specific device-support prompt as needed, then **Run** and follow the synthetic smoke checks. One phone was discoverable, but signing identity/profile/team were unverified. Generic Simulator compilation, unsigned physical compilation, signing, installation and interactive testing are separate stages; no successful component setup or installation is claimed. Simulator repair is not automatically a physical-phone prerequisite. Account/signing/device decisions remain owner-operated.

Native five-tab study/play behavior and local atomic JSON remain the delivered base; Mac read-only source reconnect and reviewed restore are integrated. The [manual career pipeline](../opportunities.md) is reviewed and merged in PR #37; migration, remote sync, private GitHub import and native extensions are not delivered. Human acceptance does not freeze independent implementation; follow [the ordered backlog](../SPRINTS.md) and [STATE.md](STATE.md) for current integration status.

New-chat recovery prompt: **“Read AGENTS.md, docs/team/MANAGER.md, docs/team/STATE.md and docs/team/COORDINATOR.md. Take over Team HQ, inspect the live dashboard/source/agents, and continue the highest ready item under the current user policy.”**
