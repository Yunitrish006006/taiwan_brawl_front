# Frontend CI trigger overview

## Before

For changes matching `game-package-platforms.yml`, both a feature-branch push and the corresponding pull request triggered the same 21-job cross-platform workflow. Their concurrency groups differ because `github.ref` is a branch ref for push and a pull-request merge ref for PRs. A normal update to an open PR could therefore schedule 42 jobs from this workflow.

The separate speed-camera integration workflow adds three jobs on PRs, and external security checks can add their own checks. For example, PR #10 showed 46 checks: 42 game-platform jobs, three speed-camera jobs and one external security check. These are job instances, not 46 different test types; exact check counts can vary with events and third-party integrations.

## After

- A feature-branch push does not by itself run the game-platform workflow. Opening or updating a PR still runs all 21 jobs whenever its existing path filters match.
- A push to `main` with matching paths still runs all 21 jobs against the merged commit. This is a separate validation after merging, not a duplicate of the PR commit.
- `workflow_dispatch` remains available for an explicit branch-only run before a PR exists.
- All path filters, platform matrices, test/build commands and the separate speed-camera workflow remain unchanged. No security or release checks are removed.
- With the same PR #10 event pattern, the expected PR check set becomes 21 game-platform jobs, three speed-camera jobs and the external security check (25 total when that external check is present). This is an expected event count, not a completed CI result.

GitHub's event rules decide which workflow file and commit are evaluated. Changes to workflow triggers should be checked both as a feature-branch push and as a PR before merging; the merged `main` push should be observed separately.
