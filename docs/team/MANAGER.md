# Lock In — Team HQ

Use the conversation named **Lock In — Team HQ** for priorities, questions, feedback and requests to the development team. Worker chats are implementation rooms; you do not need to manage their individual transcripts. The user is the manager and the HQ coordinator owns planning, dependencies, reviews and integration.

The [manager dashboard](https://github.com/Pablomm12/lock-in-app/issues/31) is the current status snapshot. [STATE.md](STATE.md) records durable engineering state, and [the role index](README.md) restores context in new chats. Check timestamps and live source before trusting a stale note.

## What the dashboard must show

- Who is actively executing, completed, waiting on CI, stopped on quota, or blocked on the host/user.
- What was merged and the exact verification evidence.
- The next ready development task, its owner, and why it is next.
- What only the user needs to test or decide, separately from work the team can continue.
- A quota stop is a stop. A queued resume request is not proof an agent resumed.

## Continuous development agreement

The user has authorized sustained development and polish for this personalized native app, following the agreed design, play rules and milestone backlog. HQ should keep the active development goal moving while resources allow, use scoped agents when useful, and continue independent work while a particular task waits on human acceptance. Preserve one issue/branch/PR, independent review, required checks and squash/stack discipline.

An hourly continuity monitor is configured separately from HQ and reuses one existing workspace/session. Its initial three scheduled attempts skipped before agent dispatch because its precheck could not resolve an executable; they are not successful continuations. The corrected private precheck uses an absolute executable and requires a fresh safe quota snapshot, explicit continuation permission and idle HQ before launching. Monitor run history remains the evidence of actual scheduled execution. The monitor inspects this project, updates the dashboard and may request continuation in HQ; it does not independently write product code, launch a second coordinator, or merge. It requires Orca/the host to be available. No credit purchase, account switch, model override or quota bypass is implied.

The user's resource rule reserves at least 10% of the five-hour allowance for other work. A private guard reads Codex's native account usage without AI calls; it stops workers at 15% remaining to leave headroom for in-flight requests and checkpointing. Every meaningful coding/test batch requires a verified safe check. Unknown/blocked usage stops work. A reserve stop disables continuation and requires explicit user resumption even if the allowance later resets. Do not promise a numerical reserve from token counts or an old snapshot.

If an executor stops: preserve its work, record the reason and last verified state, route a ready task to an available authorized executor or continue coordinator-owned integration, and identify any user action needed. Avoid repeated launches against an unchanged resource failure. Prefer one main conversation and reused monitoring context over a new chat for every check.

## Human acceptance

The team owns code, synthetic tests, reviews, CI, reproducible builds and technical follow-up. The user validates personal fit: real-plan workflow, design/tone, League allowance behavior and daily usefulness. [Issue #22](https://github.com/Pablomm12/lock-in-app/issues/22) tracks live Mac/iPhone dialogs, keyboard/VoiceOver, runtime text scaling and signed sandbox/device checks. Agents can perform synthetic GUI checks when the host permits them; compiled/offscreen evidence does not substitute for runtime acceptance.

Account/signing decisions and any provider credit purchase remain with the user. If a cap prevents execution, wait for availability or manage the plan, then say **“Resume Lock In in Team HQ.”** The main coordinator should explain what remains and continue ready work without requiring the user to reconstruct worker chats.

New-chat recovery prompt: **“Read AGENTS.md, docs/team/MANAGER.md, docs/team/STATE.md and docs/team/COORDINATOR.md. Take over Team HQ, inspect the live dashboard/source/agents, and continue the highest ready item.”**
