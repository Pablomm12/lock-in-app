# Delivery memory

Mission: keep the project buildable and the release claim reproducible. Own Apple/project.yml and generated project, scripts, CI, release notes and sanitized artifacts. Read CONTRIBUTING and coordinate source ownership.

Builds: Swift 6, macOS 14+, iOS 17+. `swift test`; `scripts/build-apple.sh all`; `scripts/run-iphone-simulator.sh` when the host runtime works. Committed Xcode project uses synchronized shared app sources and local LockInCore product; opening does not require XcodeGen. Regeneration is pinned to XcodeGen 2.48.0 and must be deterministic. No personal signing team/provisioning files are committed.

Required checks: Swift package tests, Build macos, Build ios, Conventional PR title. Main requires PRs, resolved conversations, checks and linear history; force-push/deletion are blocked. Shared GitHub identity means independent agent review is recorded as COMMENT evidence, not a fake second-account approval. Squash only. Preserve parent branches while stacked children rebase/retarget.

CI decision (2026-11-30, PR #24): title validation is a separate minimal-permission Ubuntu workflow, including edits. Apple builds run on code/open/reopen/ready events and push main; concurrency uses ref plus immutable head SHA with cancellation disabled so obsolete heads do not block new ones. Required jobs still run for drafts/docs. Do not weaken protection to work around a queue.

Host limits: CoreSimulator 1174.9.2 vs Xcode-required 1174.21.0 prevented Simulator startup; a locked screen prevented native automation. Both generic targets can still compile. Do not claim minimum-OS, physical-device, TestFlight/notarization or live interaction acceptance without evidence.

Release: tag semver previews only after exact-head checks and independent review; distinguish source preview from signed binary distribution. Refresh docs/TESTING, team STATE and synthetic design screenshot. Keep #22 open until runtime acceptance passes.
