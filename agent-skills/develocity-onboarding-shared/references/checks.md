# Follow the checks

The pull request is not finished when it is opened. Wait for its checks and read any failure. On GitHub:

```
gh pr checks <n> --watch
gh run view --job <job id> --log-failed
```

On another forge, use its CLI or API (`glab ci status`, the Bitbucket pipelines API, `az pipelines runs show`). If the result cannot be read from here, say the checks were not seen rather than reporting the pull request as green.

Each failure falls into one of these buckets, plus those the skill adds:

- **The change broke the build**: a configuration that does not parse, a pipeline edit that is wrong for that provider, a lock file that no longer matches. Fix it.
- **The change broke the build only because something is not there yet**: the secret, a permission, a server-side setting. Still the change's fault: nothing in it may fail a build before its prerequisites exist. Fix it so the missing piece degrades to a warning; do not answer it by asking for the prerequisite.
- **The repository's own gate**, which the change cannot satisfy: a CLA or DCO sign-off, a required approval, a fork without access to secrets, a commit-signing rule, a codeowner review. Say in the pull request which gate is red and what unblocks it (a CLA is signed by the author, a DCO needs `git commit -s`, secrets are unavailable to pull requests from forks by design), and tell the user.

Before calling any failure unrelated, pre-existing or flaky, **check the base branch**: look at its own recent runs of the same job. Red there, it is not this change's; green there, it is. Never assert this without having looked.

**A fix-up is confirmed like the pull request was**: the approval covered that diff, not the next one. Show the user each fix-up's diff and the failure it answers, and push only on their go-ahead. Add commits rather than force-pushing over what maintainers may already have read. An edit to the pull request description is confirmed the same way.

Report the final state plainly: green, or red with its bucket and why.
