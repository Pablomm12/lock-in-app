# Contributing

Read [AGENTS.md](AGENTS.md), the [integration contract](docs/CONTRACT.md), and the relevant [local Swift skill](docs/SKILLS.md) before changing shared code. Use synthetic plans and learning history in code, fixtures, screenshots, issues, and PRs. Never publish personal vault content, local machine paths, tokens, credentials, signing teams, or provisioning files.

## One feature per issue and PR

1. Open or select one small issue with clear acceptance criteria from [the delivery plan](docs/SPRINTS.md).
2. Fetch `origin`, branch from the latest `origin/main`, and keep the change scoped. Coordinate file ownership before editing another worker's files.
3. Use English Conventional Commit subjects, for example `fix(storage): retain corrupt state during recovery`. New review follow-ups use new commits.
4. Run `swift test`, `scripts/build-apple.sh all`, and relevant checks in [TESTING.md](docs/TESTING.md). Record evidence and limits honestly; a generic Simulator build is not a device run.
5. Fetch and rebase onto `origin/main` before opening or updating the PR. Never merge main into the feature branch. If a published branch was rebased, push with `--force-with-lease`.
6. Reference the issue with `Closes #…`, use an English Conventional Commit PR title, and request independent review. Squash merge only after independent review and required checks pass.

Stack dependent PRs when it makes the diff easier to review. Target the parent branch until it merges, keep its old tip, then rebase only the child commits onto `origin/main`, push with `--force-with-lease`, retarget, and inspect the diff again. Independent work stays based on main.

The repository requires package tests, both platform builds, Conventional PR titles, resolved conversations, and linear history on main. Force-pushes and deletion are disabled. Agents share the owner's GitHub identity, so independent agent review is recorded as a review comment with evidence; the repository does not pretend this is a second human account's approval.

## Apple project changes

Open the committed `Apple/LockIn.xcodeproj` without a generator install. `Sources/LockInApp` is a synchronized folder used by both app targets; new shared Swift files join automatically. `LockInCore` comes from the local root package. Keep core Foundation-only and avoid duplicate target-specific source trees.

When project settings change, edit `Apple/project.yml`, use **XcodeGen 2.48.0**, and run `scripts/generate-apple-project.sh`. Commit the resulting project together with its specification. A second generation should be identical. Builds need Xcode 16+ / Swift 6; generation with XcodeGen 2.48.0 needs Swift 6.1+ on macOS 14+. The generator is optional for opening/building; see the [pinned release](https://github.com/yonaskolb/XcodeGen/releases/tag/2.48.0) if Homebrew offers a different version.

No signing team is committed. CLI builds explicitly disable signing; physical-device/distribution setup belongs in a separate task. Do not add empty widget, notification, or activity targets merely to show future intent.

## Product and data rules

Imported Markdown is untrusted data. The app never writes into the imported vault. Time calculations accept a clock/calendar and do not treat historical plan dates as deadlines. Local versioned atomic JSON is the first persistence milestone; SwiftData/CloudKit migration is a later explicit boundary described in [ARCHITECTURE.md](docs/ARCHITECTURE.md). Preserve unreadable state and show errors rather than silently resetting progress.

Contributions to the project use [MIT](LICENSE); retain the separate MIT notices for imported skill content.
