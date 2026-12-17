---
name: develocity-onboarding-shared
description: Shared references and scripts of the develocity-onboarding skills (CI provider detection, access keys, Develocity API calls and access check, pull request and checks guidelines, interactive mode, connection and uncommitted-changes checks, rules). Read only when another develocity-onboarding skill points to one of its files; it does nothing on its own.
license: Apache-2.0
compatibility: Installed next to the develocity-onboarding skills that use it. The API script needs bash (Git Bash or WSL on Windows) and curl.
---

# Develocity onboarding: shared

This folder is not a task of its own. The `develocity-onboarding` skills point to its files, as `shared/<file>`, for the behaviour they have in common. Asked to run it directly, say which skills use it and stop.

| File | What it covers |
| --- | --- |
| `references/ci-providers.md` | the environment variable and repository marker of each CI provider |
| `references/access-key.md` | the user's key and how to provision one; the CI key |
| `references/develocity-api.md` | how to call the API, and the API access check |
| `references/connected.md` | the project is connected to Develocity |
| `references/uncommitted-changes.md` | uncommitted changes before any edit |
| `references/interactive-mode.md` | what non-interactive means |
| `references/pull-request.md` | the target's rules, title linting, tracking reference, branch, confirmation |
| `references/checks.md` | following the pull request's checks |
| `references/rules.md` | the rules every skill follows |
| `scripts/develocity-api.sh` | calls the API with the user's key, without showing it |

A skill's own instructions take precedence over these files where they differ.
