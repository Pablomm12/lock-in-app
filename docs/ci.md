# Continuous integration

Branch protection requires these exact check names: `Swift package tests`,
`Build macos`, `Build ios`, and `Conventional PR title`.

| Workflow | Events | Jobs and timeouts |
| --- | --- | --- |
| `apple.yml` | PR opened, synchronize, reopened, ready_for_review; push to `main` | Swift package tests: 15 minutes; each platform build: 20 minutes |
| `pr-title.yml` | PR opened, synchronize, reopened, edited, ready_for_review | Conventional PR title: 5 minutes |

All PRs run the required jobs, including drafts, documentation changes, and any
labels. Editing a PR title or body reruns only the lightweight Ubuntu title check.
The title comes from an environment variable rather than interpolation into shell
code. This workflow needs no token permissions or checkout.

The package tests and macOS/iOS SDK builds use `macos-latest`. Apple jobs have
read-only contents permission, and platform builds upload available build logs
even when the build fails.

## Concurrency and cancellation

Apple workflow concurrency uses the PR ref and immutable PR head SHA. Pushes to
`main` use the branch ref and `github.sha`. `cancel-in-progress` is `false`, so
different heads have different groups and a new head never waits on an obsolete
head's cancellation in the same group. The key also differs from the previous
ref-only group. Runs can still queue for GitHub runner capacity.

Repeated events for the same ref and head share a group and may wait for that
head's active run. The job timeouts above bound execution; a stuck cancellation
on an older SHA does not serialize newer heads. Title checks have no concurrency
group and can finish independently of Apple runner setup.

Workflow changes apply to new runs. Existing runs retain their original workflow
and concurrency settings. Inspect run and job status before intervening; repeated
cancel requests do not fix the old concurrency key. Confirm checks against the
current PR head and preserve independent review and branch protection before
squash merging.

See GitHub's [concurrency documentation](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/control-workflow-concurrency)
and [pull request event documentation](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request).
