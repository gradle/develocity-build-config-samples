---
name: develocity-onboarding-test-retry
description: Enables test retry on a project already connected to Develocity, so flaky tests show up in Build Scans and the Tests Dashboard. Detects the build tools (Gradle, Maven, sbt, npm, Python, Bazel), retries failed tests on CI only, checks the retry works with a temporary flaky test, and opens a pull request. Use when asked to enable test retry, retry failed tests, or detect flaky tests with Develocity.
license: Apache-2.0
compatibility: Needs git and the project's build tools. The GitHub CLI (gh) is optional; it is only used for GitHub repositories.
---

# Develocity test retry

Enable test retry on a project and hand the result over as a pull request.
A test that fails, then passes on retry in the same build, is reported as FLAKY in the Build Scan and, for every build tool but Python, in the Tests Dashboard.

Guide: https://docs.develocity.ai/current/guides/flaky-test-detection-guide/

Build tool specifics live in `references/<tool>.md` (`gradle.md`, `maven.md`, `sbt.md`, `npm.md`, `python.md`, `bazel.md`). Read only the ones the project needs.
`references/ci-providers.md` maps a CI provider to the environment variable that identifies it.
The snippets in `references/` are examples: never copy their comments into the project.

## Inputs

| Input                | Default                                                        | Example                                                          |
| -------------------- | -------------------------------------------------------------- | ---------------------------------------------------------------- |
| Repository           | the current directory                                          | a local path or a Git URL (cloned to a scratch directory)        |
| Max retries          | 2                                                              | N (retries after the first failure, not attempts)                |
| Fail on flaky tests  | no: a test that passes on retry passes the build               | yes                                                              |
| CI condition         | the one the Develocity configuration already uses, else step 4 | `GITHUB_ACTIONS`                                                 |
| Tracking reference   | none                                                           | an issue, JIRA ticket or other URL the pull request must cite    |
| Interactive          | yes                                                            | no (non-interactive: never asks, see Interactive mode)           |

Retries only happen on CI. A local build runs each test once, as before.

## Interactive mode

When not interactive (non-interactive), never ask the user or wait for an answer. Wherever the steps below ask or let the user choose, do this instead:

- Step 1: configure every build tool detected.
- Step 4: when no CI provider is found, use `CI` and say in the pull request that it is a guess.
- Step 6: commit on a new local branch, with the pull request title as the commit subject and the description as its body. Show the diff, branch, title and description, then stop: push nothing and create no pull request.

## 1. Detect the build tools

If a Git URL was given, clone it into a scratch directory and work there. If a folder was given, work in it, but look up to the repository root for the CI pipelines (step 4) and the contribution rules (step 6).

Before any edit, record the tree as it is: `git stash create` prints a commit holding the uncommitted changes to tracked files, and nothing on a clean tree, where `HEAD` is used instead. That commit is the base of the check for failures the change did not cause (step 5.2), with the untracked files, `git ls-files --others --exclude-standard`, listed at the same time, so a test broken by the user's work in progress is not blamed on the change.

Look for these markers at the root, then in sub-directories (skip `node_modules`, `build`, `target`, `bazel-*`, `.venv` and other generated directories):

| Marker                                                                                           | Tool   | Reference   |
| ------------------------------------------------------------------------------------------------ | ------ | ----------- |
| `settings.gradle(.kts)`, `build.gradle(.kts)`                                                    | Gradle | `gradle.md` |
| `pom.xml`                                                                                        | Maven  | `maven.md`  |
| `build.sbt`                                                                                      | sbt    | `sbt.md`    |
| `package.json` with a `test` script or a Jest, Mocha or Cypress dependency                       | npm    | `npm.md`    |
| `pyproject.toml`, `setup.cfg`, `pytest.ini`, `tox.ini` or `requirements*.txt`, with pytest tests | Python | `python.md` |
| `MODULE.bazel`, `WORKSPACE`, `WORKSPACE.bazel`                                                   | Bazel  | `bazel.md`  |

A nested `pom.xml`, `build.gradle(.kts)` or `settings.gradle(.kts)` that belongs to a build found higher up (a module, an included build such as `build-logic`) is part of it, not a separate build.

Tell the user which build tools were found, where, and by which marker. Unless non-interactive, ask which ones to configure, all by default.

## 2. Check the requirements

For each build, inspect the code and skip the build, saying why, if any of these is true:

- It is not connected to Develocity (see `references/<tool>.md`). Point to the `develocity-onboarding` skill, or for Python to the agent's documentation: https://docs.develocity.ai/python/current/python-agent/
- It uses the Gradle Enterprise plugin or extension instead of Develocity. Say that it must be migrated to the Develocity plugin or extension first.
- The plugin, extension, agent or test framework is below the minimum version in `references/<tool>.md`. Say which upgrade would unblock it, and never upgrade it as part of this change. A build that already retries tests (step 3) is not skipped here: step 3 reports it as configured, whatever its version.
- It has no tests.

Stop when no build is left.

## 3. Existing retry mechanisms

Look for a retry mechanism each build tool already has: `references/<tool>.md` lists what to look for.

Decide per build: a repository can hold several separate builds of the same tool (two Gradle builds side by side, a Jest and a Mocha package), and each is judged on its own.

The scope of an existing mechanism decides:

- A build retry: set for a whole test task, goal, runner or module, whatever it names (all modules or only some, Surefire but not Failsafe, Cypress but not Jest). The build already has test retry configured: it is a choice the project made. Skip that build and change nothing in its configuration, not the number of retries, the CI condition or fail on flaky tests. Tell the user that test retry is already configured and how: the mechanism, the number of retries, the CI condition (or that it retries local builds too), whether flaky tests fail the build, and what it does not cover (modules, tasks or test runners without retry). Say it in the pull request too, under "Not changed".
- A specific-test retry: set on a few named tests or targets only (a JUnit `@RetryingTest`, a Bazel `flaky = True` target, a `this.retries(...)` in one Mocha test, ...). It is not a build retry: configure the build, leave them alone and mention them in the pull request.

`references/<tool>.md` lists the mechanisms, and the cases that are neither, e.g. a retry turned off on purpose or a plugin that conflicts.

Stop without a pull request when no build is left, and tell the user why.

## 4. CI condition

Retries only happen on CI. Unless given as an input, reuse the environment variable the Develocity configuration already checks, e.g. the one behind `isCI` in `settings.gradle.kts`, in `backgroundBuildScanUpload` in `.mvn/develocity.xml`, in `isCI` in `build.sbt`, or in the CI tag of `develocity.config.js`. Reuse the variable name, not the value: a `val` in a settings file cannot be read from a build script.

When reusing the project's check, also infer the CI providers from the repository (`.github/workflows/`, `Jenkinsfile`, `.gitlab-ci.yml`, `.teamcity/`, `bamboo-specs/`, ...). When the check reused is the generic `CI`, or misses a provider found, OR in that provider's variable from `references/ci-providers.md`, in the retry's own condition only, never by editing the project's check, which other settings may read, and say in the pull request which variables were added: a Jenkins or Bamboo build never sets `CI`, so it would never retry.
Bazel has no variable: CI is whatever passes `--config=test-retry` (`references/bazel.md`).

When there is none, take the variables of the providers found from `references/ci-providers.md`. With several providers, the check is an OR of their variables.
When the provider is not in `references/ci-providers.md`, take a variable from its predefined-variables documentation that is always set and unique to it, and say in the pull request where it comes from; unless non-interactive, confirm it with the user first.
When no provider can be identified, ask the user. Fall back to `CI` when they do not know, and say in the pull request that it is a guess.

From here on, `<CI_VAR>` stands for that check. Test for presence, never for a value.

## 5. Configure and verify

For each build tool:

### 5.1 Configure

Apply the configuration from `references/<tool>.md` with the inputs.

Keep the diff minimal: configure each build once, in the one shared place that reaches all its tests, never module by module when such a place exists. Touch a module only when no shared place reaches it. Do not reformat, reorder or reword anything else. The shared place:

- the convention plugin the projects with tests apply, else the root build file, as `references/gradle.md` decides (Gradle)
- the parent POM every module inherits from, usually the root `pom.xml` (Maven)
- the `ThisBuild` settings in `build.sbt` (sbt)
- the test runner configuration file the project already has (npm)
- the place the project already declares its test dependencies and pytest options (Python)
- `.bazelrc`, and the CI command that runs `bazel test` (Bazel)

Configure every test task, goal or target, not only the default one, e.g. Gradle `integrationTest` and Maven Failsafe too.
When fail on flaky tests is asked for and `references/<tool>.md` says the tool cannot do it, tell the user, and say so in the pull request.

### 5.2 Verify

Prove the retry works with a temporary flaky test: it fails on its first attempt and passes on the next, as shown in `references/<tool>.md`. Put one next to the existing tests, in their language and framework, for each kind of test task (e.g. Gradle `test` and `integrationTest`, Surefire and Failsafe) and each test framework the build uses, one module each.
Before editing a tracked file only for the test (e.g. a Bazel `BUILD` file), check it has no uncommitted change (`git status --porcelain -- <path>` is empty), else copy it to the scratch directory first.

Install the dependencies first, as CI does (`npm ci`, a virtual environment with the test requirements, ...).
The builds publish Build Scans with the access key the developer already has. Every tool but Bazel reads `DEVELOCITY_ACCESS_KEY`. Gradle also reads `${GRADLE_USER_HOME:-$HOME/.gradle}/develocity/keys.properties`, Maven `~/.m2/.develocity/keys.properties`, and sbt `~/.sbt/1.0/.develocity/keys.properties`, where `develocityProvisionAccessKey` stores it. npm and Python read a keys file only when their Develocity configuration names one, e.g. `fromPropertiesFile(inGradleUserHome())`. Bazel reads the developer's git-ignored `develocity.bazelrc`. Check the presence of a key only, never its value: `[ -n "${DEVELOCITY_ACCESS_KEY:+set}" ]`, `grep -qs '^<server host>=' <keys file>`. When none holds a key for the server, ask the user to set one, never for its value, and never copy a key from one of these files into another tool's environment; non-interactive, verify from the console only and say so in the pull request. Never write a key to a file, and never show output that could hold one.

Run the tests of that module, as shown in `references/<tool>.md`. The temporary tests clean up after themselves, so no command removes anything between runs. When the CI run passes without a retry, a previous run left its marker behind, and this run deleted it: run again.

Running the CI way on a developer machine must neither store in the shared remote build cache, which often stores whenever the CI variable is set, nor take test results from a cache, which would prove nothing. Turn the build cache off for every CI-way run, the final one included: `--no-build-cache` for Gradle, `-Ddevelocity.cache.local.enabled=false -Ddevelocity.cache.remote.enabled=false` for Maven, and for sbt the session setting in `references/sbt.md`. npm, Python and Bazel's `test-retry` config read and store nothing.

With several CI variables, `<CI_VAR>=true` below means one of them, and `env -u <CI_VAR>` all of them (`env -u A -u B`). Run the CI way once per variable, each alone, so that every branch of the condition is exercised: at least the check that is quickest for the tool (the profile list for Maven), the full CI-way run with one of them.

Running "the CI way" means with `<CI_VAR>` set, plus what the configuration needs on top of it or instead: `--config=test-retry` for Bazel, `--retries <max retries>` for a Mocha JSON or YAML config, and the `-D` retry properties for Maven next to an `activeByDefault` profile (with `<CI_VAR>` still set, as the temporary test needs it).

1. The CI way: the test is retried and reported as flaky. The build passes, or fails when fail on flaky tests is on. Take the Build Scan link from the output.
2. The local way, without any of these: the test is not retried and the build fails. The temporary test fails on every attempt there, so a failed build alone does not prove there was no retry: check for the single-attempt evidence given in `references/<tool>.md`.

When fail on flaky tests is on, both runs fail: tell them apart with the lines given in `references/<tool>.md`.

The evidence is local: the test report and the console, as `references/<tool>.md` shows, plus the same test passing with `<CI_VAR>` and failing without it. No Develocity API call is needed. The Build Scan link of the CI run goes in the pull request, so the reviewer can see the test as FLAKY in Develocity; when no Build Scan was published (no access key), say so.

When a run does not behave as expected, fix the configuration and run again. A failure the change did not cause is not fixed: a test that fails the same way without the change (run it in `git worktree add --detach <scratch dir>/base <base>`, with the base recorded in step 1, after copying there the untracked files listed in step 1, which the base commit does not hold, and installing the dependencies, then `git worktree remove` it), an environment problem (a missing service, a port in use, a network error), or, with fail on flaky tests on, an existing flaky test now failing the build, which is the feature working. Name the test and why, tell the user, and list it in the pull request. When the build tool is not available locally, use the project's wrapper, or a launcher that installs nothing in the project (`npx --yes @bazel/bazelisk`, which honours `.bazelversion`); when none works, say so in the pull request instead of claiming it was checked.

Then, before moving to the next build tool, delete the files you created (the temporary test, and its build outputs when they are not git-ignored), each by its path inside the repository, never with a wildcard or a recursive delete, and restore the tracked files you edited only for the test (e.g. a Bazel `BUILD` file) to the content they had before: with `git checkout -- <path>` when it had no uncommitted change, else from its copy in the scratch directory. Then check `git status`: only the files step 6 commits are left (configuration, CI pipeline files, test dependencies and their lock file), and the user's own changes are untouched.

Finally, run the build's usual test command once the CI way and once the local way, so that the tests really run and nothing is stored in the remote cache: both pass, but for failures the change did not cause, as above. E.g. `./gradlew check --rerun-tasks --no-build-cache`, `./mvnw verify -Ddevelocity.cache.local.enabled=false -Ddevelocity.cache.remote.enabled=false`, `bazel test --nocache_test_results //...`, and for sbt `test` after the session setting of `references/sbt.md`. Up-to-date or cached results prove nothing.

## 6. Pull request

Never commit on the default or integration branch. Commit only the files this skill changed: configuration, CI pipeline files, test dependencies and their lock file; check `git status` before staging. Use the repository's branch naming, else `enable-test-retry` (`enable-test-retry-<folder>` for a single folder input). Title, also the commit subject: `Enable test retry on CI to detect flaky tests`. Read the target's pull request template, `CONTRIBUTING.md`, `AI_POLICY.md`, `AGENTS.md` and `CLAUDE.md` first, with the documents they point to, and follow them, e.g. a DCO sign-off (`git commit -s`) or a tracker link in the commit body. The title is often linted: take the rule from a workflow that reads the pull request title (`amannn/action-semantic-pull-request`, a `pr-title` or `lint-pr` workflow) rather than from the template's examples. If the template or the contributing guide requires a linked issue or ticket, use the tracking reference. When none was given, offer to file one: show its exact title and body, and let the user create it as written, edit it first, or give an existing reference instead; non-interactive, file nothing and say in the description that a reference is required. Cite a given tracking reference where the template asks for it, else in the description; for a GitHub issue, with a closing keyword: `Fixes #123`.

Keep the description short:

```
Changes:
- <build tool (paths)>: <files changed>, up to <N> retries on CI (<CI_VAR>)[, fails the build on flaky tests]
- A test that passes on retry passes the build[, except where marked]

Checked with a temporary flaky test, not part of this change:
- <build tool (paths)>: retried and reported as flaky on CI (<Build Scan link> | no Build Scan: no access key), not retried locally

Not changed:
- <build tool (paths)>: test retry already configured: <mechanism>, <N> retries, <CI condition, or local builds too>, <flaky tests fail the build or not>[, not covering <modules, tasks or runners>]
- <build tool (paths)>: <the case references/<tool>.md names, e.g. Develocity test retry turned off on purpose in gradle.properties, pytest-rerunfailures installed>
- <retry on specific tests kept, e.g. `flaky = True` on a Bazel target, a JUnit `@RetryingTest`>
- <build tool or module skipped, with the reason, e.g. TestNG under Maven>
```

Group the builds of a same build tool on one line. Leave out a section with nothing in it. Add what could not be done, e.g. fail on flaky tests not supported by a tool, a build tool not available locally, a CI variable that is a guess, and the failures the change did not cause (step 5.2). Nothing else.

Without push access, fork the repository and open the pull request from the fork. Show the user the diff, branch, title, description and target (upstream or fork), and fork, push and create the pull request only once they agree; non-interactive, none of these.
Then wait for the checks (`gh pr checks <n> --watch`, `gh run view --job <job id> --log-failed`, or the forge's own CLI) and read each failure:

- The change broke the build: fix it.
- The repository's own gate (a CLA, a DCO sign-off, a required approval, secrets unavailable to forks): say in the pull request which gate is red and what unblocks it, and tell the user.
- Anything you would call unrelated or flaky: first check the same job on the base branch. Red there, it is not this change's; green there, it is, unless a test is reported flaky and fail on flaky tests is on: that is the feature working. Name the test in the pull request and tell the user; do not change the test or the configuration.

Show the user each fix-up's diff and push it only once they agree, as a new commit. Report the final state: green, or red with why.

## Not tested yet

These paths have not been run by the skill's authors. When the run takes one, say in the pull request that it is not tested yet.

- Cypress, including fail on flaky tests (13.4+)
- Gradle below 8.8 with project isolation, a Groovy convention plugin, a convention plugin written as a class
- Maven next to an `activeByDefault` profile (the properties on the pipeline command)
- the build cache turned off for the CI-way runs (Maven properties, sbt session setting), against a build with a remote cache
- Jest with a multi-project config
- Bazel next to `flaky = True` targets (at least 3 attempts)
- restoring a file edited for the temporary test that had uncommitted changes
- pytest with no `conftest.py` in the rootdir (a new one is created)
- CI providers ORed into a reused check that misses them
- the retry added to an existing settings-file `gradle.allprojects` block

## Rules

- Never keep the temporary flaky test or its marker in a commit.
- The retries this skill adds never apply to local builds. A retry the project already has is left as it is, even when it runs locally.
- Never print an access key or write it to a file, and never read the content of a key file.
- Nothing is pushed, created or edited remotely, an edit to the pull request included, without the user seeing it first.
