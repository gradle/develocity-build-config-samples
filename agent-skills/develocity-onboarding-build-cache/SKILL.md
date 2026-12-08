---
name: develocity-onboarding-build-cache
description: Turns on the Develocity Build Cache for a repository already onboarded to Develocity. Detects the build tools (Gradle, Maven, sbt, Bazel), reuses the server and CI check the Develocity configuration already has, lets CI write to the remote cache only when it has an access key, checks the cache locally, opens a pull request, and confirms from CI and Build Scans that the remote cache is filled and hit. Also reviews a build cache that is already on. Use when asked to enable, set up, review or fix the Develocity build cache or remote build cache for a project that already publishes Build Scans.
license: Apache-2.0
compatibility: Needs git, network access and the project's build tools. The GitHub CLI (gh) is optional; it is only used for GitHub repositories.
---

# Develocity Build Cache

Turn on the Develocity Build Cache for a repository that already publishes Build Scans, hand the
change over as a reviewable pull request, and show on CI that the remote cache fills and hits.

It is the next step after the `develocity-onboarding` skill, which publishes Build Scans only and
leaves the cache off.

Reference files (read only the ones the run needs):

- `references/<tool>.md`: what to look for, the configuration, the merge rules and the checks for
  one build tool: `gradle.md`, `maven.md`, `sbt.md`, `bazel.md`
- `references/ci-providers.md`: CI provider to the environment variable that identifies it
- `references/verification.md`: reading stores and hits from CI and Build Scans

The snippets in `references/` are examples: never copy their comments into the project.

## Inputs

| Input | Default | Example |
| --- | --- | --- |
| Repository | the current directory | a local path or a Git URL (cloned to a scratch directory) |
| Remote cache | the server's built-in cache | Develocity Edge, through Edge discovery (step 4) |
| Local builds (Gradle) | no: Gradle builds use the cache on CI only | yes: `org.gradle.caching=true`, every build |
| CI condition | the one the Develocity configuration already uses, else step 3 | `GITHUB_ACTIONS` |
| Tracking reference | none | an issue, JIRA ticket or other URL the pull request must cite |
| Interactive | yes | no (non-interactive: never asks, see Interactive mode) |

Notes
- Never ask for, read, or write an access key. Onboarding already put one in CI; this skill only
  makes the cache use it.
- **Detect first, then ask once.** Read everything steps 1 to 3 can find before asking anything.
  Then put every open question of steps 1 to 4 in one message, each with the detected facts and a
  recommended answer. Ask again only about what the answers change.
- npm has no build cache. A repository that only has npm builds has nothing for this skill.

## Interactive mode

When not interactive (non-interactive), never ask the user or wait for an answer. Wherever the
steps below ask or let the user choose, take the recommended answer, as follows, and say in the pull
request description what was decided that way:

- Step 1: on an unpushed onboarding branch, add the cache to that branch.
- Step 2: leave a cache turned off outside the Develocity configuration as it is; leave a build with
  another remote cache out; for a cache that is already on, list the review findings and change
  nothing.
- Step 3: replace a check on `CI` with the provider's variable, in the Build Scan upload condition
  too. Use a provider's variable that is not in `references/ci-providers.md`, and say where it comes
  from. When no provider is found, use `CI` and say that it is a guess.
- Step 4: the built-in cache, or the node a build already uses. Every prerequisite is unknown and
  goes under *Before merging*.
- Step 5: leave release, publish and deploy commands as they are, and say whether each uses the
  cache.
- Step 7: file no issue. Commit on a new local branch, or on the onboarding branch, with the pull
  request title as the commit subject and the description as its body. Show the diff, branch, title
  and description, then stop: push nothing and create no pull request.

## 1. Check the repository is onboarded

Look for the Develocity configuration each build already has, as `references/<tool>.md` describes:

| Marker | Tool | Reference |
| --- | --- | --- |
| `settings.gradle(.kts)`, `build.gradle(.kts)` | Gradle | `gradle.md` |
| `pom.xml` | Maven | `maven.md` |
| `build.sbt` | sbt | `sbt.md` |
| `MODULE.bazel`, `WORKSPACE`, `WORKSPACE.bazel` | Bazel | `bazel.md` |

Read the server URL from it. The configuration only has to be in the working tree, not merged:
when `develocity-onboarding` has just prepared a branch that is not pushed yet, offer to add the
cache to that branch, so both land in one pull request. That pull request stays onboarding's: step 7
adds to its description rather than replacing it, and the cache is verified after the merge, once
the secret exists (`references/verification.md`, *Forks*).

For each build, skip it and say why when:

- **It is not connected to Develocity**, or only through CI injection (`develocity-injection-enabled`
  on `gradle/actions/setup-gradle`, the Gradle Jenkins plugin, the Develocity GitLab templates): the
  cache is configured in the build, so the plugin or extension has to be there first. Point to the
  `develocity-onboarding` skill.
- **It uses Gradle Enterprise** (`com.gradle.enterprise`, `gradle-enterprise-maven-extension`,
  `sbt-gradle-enterprise`): point to `develocity-onboarding`, which migrates it.
- **It is below a floor in `references/<tool>.md`**: say which upgrade unblocks it. Never upgrade
  the build tool as part of this change.

Stop when no build is left.

## 2. Review the current cache state

For each build, look for what `references/<tool>.md` lists under *Current state*:

- **The Develocity cache is off**, as `develocity-onboarding` leaves it: the normal case. Go on.
- **It is off somewhere else**: `org.gradle.caching=false`, `--no-build-cache`, or a
  `develocity.cache.*.enabled=false` property in a pipeline, a script or a module. Someone may have
  turned it off on purpose. List each with where it is, and ask whether to remove it.
- **Another remote cache**: Gradle's `HttpBuildCache` or another remote, Apache's
  `maven-build-cache-extension`, a Bazel `--remote_cache` or `--remote_executor` on another service
  (BuildBuddy, EngFlow, a self-hosted cache). A build takes one remote cache, so stop and ask: replace
  it, or leave this build out.
- **The Develocity cache is already on**: review it against the configuration in
  `references/<tool>.md` and list each difference: a store gate on `CI` rather than the provider's
  variable, a store that does not need an access key, a store open to every build, Maven CI without
  `clean`, a Bazel cache passed without its key check, a `GRADLE_ENTERPRISE_ACCESS_KEY` the gate never
  reads. Ask whether to fix them. A review with nothing to fix ends here, with the findings.

## 3. CI condition

Only CI writes to the remote cache. Unless given as an input, reuse the environment variable the
Develocity configuration already checks: the one behind `isCI` in the settings file, in
`backgroundBuildScanUpload` in `.mvn/develocity.xml`, in `isCI` in `build.sbt`. Reuse the variable
name, not the value.

When there is none, or it is the generic `CI`, infer the CI provider from the repository
(`.github/workflows/`, `Jenkinsfile`, `.gitlab-ci.yml`, `.teamcity/`, `.circleci/`,
`azure-pipelines.yml`, `.buildkite/`, `bitbucket-pipelines.yml`, `.travis.yml`, `bitrise.yml`,
`bamboo-specs/`) and take its variable from `references/ci-providers.md`. Several providers can
match: the check is then an OR of their variables. Jenkins, TeamCity, Bamboo and GoCD do not set
`CI`, so a store gate on `CI` never fills the cache from them. Offer to replace it, in the Build Scan
upload condition too, so both agree.

When a provider is not in `references/ci-providers.md`, take a variable from its predefined-variables
documentation that is always set and unique to it, confirm it with the user, and give the row to add
with a link to that page. Do not edit the reference file yourself. When no provider can be
identified, ask; fall back to `CI` only when the user does not know, and say in the pull request
that it is a guess.

From here on, `<CI_VAR>` stands for that check. Test for presence, never for a value. Bazel has no
variable: CI is whatever passes the cache flags (`references/bazel.md`).

Then find the jobs that build, and where each runs its build command: the pipeline file, or a
script it calls. Step 5 changes those commands. When the pipeline is not in the repository (a
job configured on the CI server, a shared library), the pull request says what to change there.

## 4. Prerequisites

Most of these live on the server and cannot be read from the repository. Put each to the user in
the single round of questions: yes, no, or unknown. An **unknown** goes under *Before merging* in
the pull request.

| Requirement | Without it |
| --- | --- |
| The user whose access key CI uses may "Read and write Build Cache data" | every store is refused with a `403`, and the remote cache stays empty |
| CI's key covers the cache host | with a Build Cache Node on its own host, the key is not sent to it: the secret's value needs a second entry, `<server host>=<key>;<node host>=<key>` (Gradle, Maven, sbt) |

**Which cache.** The server's built-in cache by default. When the runners are far from the server,
Develocity Edge serves the cache near them, through Edge discovery: the plugin or extension asks the
server for the Edge at the location set on the CI key's user (*My Settings - Location*). It needs
the floors and the setting in `references/<tool>.md`, and access key authentication. A build that
already uses a Build Cache Node keeps it; say in the pull request that Develocity 2027.1 ends support
for the node and that Edge replaces it.

**Anonymous reads.** Check whether a build without a key can read from the cache. A request for an
entry that does not exist tells it apart, and sends no credential:

```
curl -s -o /dev/null -w '%{http_code}\n' https://<cache host>/cache/00000000000000000000000000000000
```

- `404`: anonymous reads are allowed, provided this host serves the cache: a wrong host, or a
  server with its built-in cache turned off, answers `404` too. Use the host the build's
  configuration points at; run 1 on CI (`references/verification.md`) shows whether the cache is
  there. Builds that use the cache then read from it with no key.
- `401` or `403`: reads need a key. Builds without one warn once and go on without the remote
  cache. Where local builds use the cache (Maven, sbt, Gradle with `org.gradle.caching=true`), say
  in the pull request that developers need their own key to benefit:
  `./gradlew provisionDevelocityAccessKey`, `mvn develocity:provision-access-key`,
  `sbt develocityProvisionAccessKey`.
- anything else: unknown; say so.

Bazel is not affected: its remote cache is only on where a key is (`references/bazel.md`).

## 5. Configure

For each build, apply the configuration and merge rules from `references/<tool>.md`, with the
inputs. The rules are the same for every tool:

- **Read**: on for every build that uses the cache. A build that cannot authenticate warns and goes
  on. Bazel is the exception: it fails on an unreachable or unauthenticated cache, so its remote
  cache is on only with a key.
- **Write**: only when `<CI_VAR>` is set **and** `DEVELOCITY_ACCESS_KEY` is non-empty. Without the
  second condition a fork's CI build tries to push to a cache it cannot authenticate against, and
  logs the failure on every build.
- **Gradle's switch**: `org.gradle.caching` turns Gradle's build cache on. With *Local builds* left
  at no, add `--build-cache` to the CI commands instead, as Develocity's rollout guidance suggests:
  CI first, local builds later. See `references/gradle.md`.
- **Maven's `clean`**: the extension only stores when the invocation includes `clean`; add it to
  the CI commands. See `references/maven.md`.
- **Release, publish and deploy commands**: whether a release may use cached outputs is the
  maintainers' decision, so never add `--build-cache` or `clean` to them. That keeps them off the
  cache only for Gradle without `org.gradle.caching=true`. Where the configuration turns the cache
  on for every build (Maven, sbt, Gradle with `org.gradle.caching=true`), they read from it, and a
  Maven one that runs `clean` on CI with the key also writes. Name each one, say which applies, and
  ask whether to keep it off: `--no-build-cache` for Gradle,
  `-Ddevelocity.cache.local.enabled=false -Ddevelocity.cache.remote.enabled=false` for Maven. sbt
  has no such switch: say that its releases use the cache.

Extend the existing files; never replace them. Keep the diff minimal: do not reformat, reorder or
reword anything else.

## 6. Check it locally

Run the checks in `references/<tool>.md`, from the repository root, with the build's own wrapper:

1. **It loads**: the cheapest command that parses the configuration.
2. **The store gate holds**: with `<CI_VAR>` set and `DEVELOCITY_ACCESS_KEY` empty, which is what a
   fork's CI build looks like, the remote cache does not store. Where the reference shows it, with
   `<CI_VAR>` set and a dummy key, `DEVELOCITY_ACCESS_KEY=<server host>=dummy`, it would. Never use
   a real key for this. The commands run nothing cacheable, so nothing is stored. With several CI
   variables, set one at a time.
3. **The cache works** (Gradle and Maven): the same cacheable work twice, with `<CI_VAR>` unset so
   nothing goes to the remote cache. The second run loads from the local cache.

The access key a developer has exported is not needed for any of this: run every command with it
unset or set as above. The Gradle checks run with `--no-daemon`: a daemon started under another
environment can answer with that one. sbt once did the same; when an sbt result disagrees with the
environment it was given, run it again before reporting it. A check that cannot run (the build tool
is not available locally) is named in the pull request, never claimed.

**Never commit on the default or integration branch** (`main`, `master`, `develop`, or whatever the
repository merges into). Create a branch, or commit on the feature branch the user checked out.
Commit only the files this skill changed, and check `git status` before staging.

## 7. Prepare and open the pull request

Read the target's own rules before writing anything: `.github/pull_request_template.md`,
`.github/PULL_REQUEST_TEMPLATE/`, `CONTRIBUTING.md`, `AI_POLICY.md`, `AGENTS.md`. `CONTRIBUTING.md`
is usually where the binding requirement lives: a tracker, a branch named after the issue key, a
commit trailer. Follow all of them. Use the repository's own branch naming. If there is no push
access, fork and open the pull request from the fork (see *Rules*).

**The title is often linted.** Look for a workflow that reads `github.event.pull_request.title`
(`pr-title-check.yml`, `lint-pr.yml`, `amannn/action-semantic-pull-request`) and take the rule from
its configuration rather than from the template's examples.

**If the project has an AI policy, follow it.** State plainly what was used and what it did. Where
the policy asks for something that cannot be produced here, write that it was not done instead of
ticking the box.

If the template or contributing guide requires a linked issue or ticket, use the **tracking
reference**. If none was given, offer to file one: show the exact title and body, and offer to
create it as written, edit it first, or take an existing reference instead. Wait for the answer. For
a GitHub issue, write a closing keyword: `Fixes #123`.

Keep the description short. On an onboarding branch (step 1), keep onboarding's description,
including its *Before merging* line for the secret, and add these lines to it:

```
Turns on the Develocity Build Cache, served by <the built-in cache of <server> | Develocity Edge, through Edge discovery | the Build Cache Node at <URL>>.

- <files changed, per build>
- CI (<CI_VAR>) writes to the remote cache only when DEVELOCITY_ACCESS_KEY is set; <per tool: "other builds only read" (Maven, sbt, Gradle with org.gradle.caching=true) | "local builds do not use the cache until a developer passes --build-cache or sets org.gradle.caching=true" (Gradle) | "local builds and forks use the remote cache only when they opt in" (Bazel)>
- <one line per behaviour change, see below>

Checked with <commands> on <tool version>: <what they showed>.

Before merging:
- <each prerequisite from step 4 not confirmed, as the action someone has to take>
```

**Behaviour changes** are anything a maintainer would otherwise first notice in their own builds.
State each as what changed, without commentary:

- `--build-cache` added to the Gradle commands in CI, each one listed; or `org.gradle.caching=true`
  added to `gradle.properties`: the build cache is on for every build, local ones included
- Maven, sbt: the local build cache and remote reads are now on for every build, local ones included
- `clean` added to the Maven commands in CI, each one listed
- each release, publish or deploy command, and whether it uses the cache (step 5)
- developers need their own access key to read from the cache (anonymous reads off, and local
  builds use the cache)
- each review finding fixed, for a cache that was already on

Add anything that was guessed, and nothing else.

**Then stop and confirm before anything leaves the machine.** Show the user the diff, the branch
name, the target (upstream or fork), the title and the description, and wait. Push and open the pull
request only on their go-ahead. Apply any edits they ask for and show the result again.

## 8. Follow the checks and verify the cache

The pull request is not finished when it is opened. Wait for its checks and read any failure:

```
gh pr checks <n> --watch
gh run view --job <job id> --log-failed
```

On another forge, use its CLI or API (`glab ci status`, the Bitbucket pipelines API,
`az pipelines runs show`). If the result cannot be read from here, say the checks were not seen.

Every failure falls into one of four buckets:

- **The change broke the build.** Configuration that does not parse, a `clean` that deletes what a
  later step needs, a pipeline edit that is wrong for that provider. Fix it.
- **The change broke the build only because something is not there yet**: the secret, the write
  permission, the node. Still the change's fault: nothing in it may fail a build before the
  prerequisites exist. Fix it so the missing piece degrades to a warning.
- **The cache exposed a build problem**: a task or goal whose cached output is wrong because an
  input is not declared, which shows as a test or compile failure that only happens with the cache.
  Name the task or goal, and turn the cache off for it alone, or leave this build out; ask which.
  Finding why is not this skill's job (`references/verification.md`).
- **The repository's own gate**, which the change cannot satisfy: a CLA or DCO sign-off, a required
  approval, a fork without secrets, a signing rule. Say in the pull request which gate is red and
  what unblocks it, and tell the user.

**A fix-up is confirmed like the pull request was.** Show each fix-up's diff and the failure it
answers, and push only on the user's go-ahead. Add commits rather than force-pushing.

Before calling any failure unrelated, pre-existing or flaky, **check the base branch**: look at its
own recent runs of the same job. Red there, it is not this change's; green there, it is. Never
assert this without having looked.

**Then verify the cache**, following `references/verification.md`: the first green run stores, a
re-run of the same job hits. Re-running shows on the pull request, so ask first. Report per job what
was stored, what was loaded from the remote cache, and the Build Scan links; or "not verified", with
the reason. Offer to add the results to the pull request description, and update it only on the
user's go-ahead.

## Not tested yet

When a run takes one of these paths, say in the pull request that it is not tested yet.

- any build end to end on a real repository: the remote store and hit on CI
- the Gradle Groovy snippet, Maven's store gate with a key, and Bazel
- Develocity Edge through Edge discovery, and a Build Cache Node
- the review of a cache that is already on

## Rules

- **Never read, ask for, write or log an access key**, and never create a secret. The only key this
  skill types is the literal dummy of step 6.
- **Nothing is created in someone's tracker or CI without them seeing it first**: an issue, a fork,
  a pushed branch, a pull request, a re-run, an edit to the pull request. Show it, and wait.
- **Existing infrastructure is never replaced silently.** Another remote cache means stop and ask
  (step 2), and so does a cache someone turned off outside the Develocity configuration.
- **CI is detected by the provider's own environment variable**, not `CI` (step 3).
- **Writing to the remote cache requires CI and an access key.** Reading stays on for everyone,
  except on Bazel.
- **A missing access key must never fail the build.** The Gradle plugin, Maven extension and sbt
  plugin warn and go on; Bazel does not, hence its key check in the CI script.
- **Hits are reported as confirmed only with evidence** from a run: task or goal outcomes, or the
  Build Scan's cache figures. Savings are not this skill's claim.
