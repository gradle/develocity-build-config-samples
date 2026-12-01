---
name: develocity-onboarding-test-retry
description: Enables test retry on a project already connected to Develocity, so flaky tests show up in Build Scans and the Tests Dashboard. Detects the build tools (Gradle, Maven, sbt, npm, Python, Bazel), retries failed tests on CI only, checks the retry works with a temporary flaky test, and opens a pull request. Use when asked to enable test retry, retry failed tests, or detect flaky tests with Develocity.
license: Apache-2.0
compatibility: Needs git and the project's build tools. The GitHub CLI (gh) is optional; it is only used for GitHub repositories.
---

# Develocity test retry

Enable test retry on a project and hand the result over as a pull request.
A test that fails, then passes on retry in the same build, is reported as FLAKY in the Build Scan and, except for Python, in the Tests Dashboard.

Guide: https://docs.develocity.ai/current/guides/flaky-test-detection-guide/

Build tool specifics live in `references/<tool>.md` (`gradle.md`, `maven.md`, `sbt.md`, `npm.md`, `python.md`, `bazel.md`). Read only the ones the project needs.
`references/ci-providers.md` maps a CI provider to the environment variable that identifies it.
The snippets in `references/` are examples: never copy their comments into the project.

## Inputs

| Input                | Default                                         | Example                                                          |
| -------------------- | ----------------------------------------------- | ---------------------------------------------------------------- |
| Repository           | the current directory                           | a local path or a Git URL (cloned to a scratch directory)        |
| Max retries          | 2                                               | N (retries after the first failure, not attempts)                |
| Fail on flaky tests  | no: a test that passes on retry passes the build | yes                                                              |
| CI condition         | the one the Develocity configuration already uses, else step 4 | `GITHUB_ACTIONS`                                  |
| Tracking reference   | none                                            | an issue or ticket the pull request must cite                    |
| Non-interactive      | no                                              | yes (never asks, see Non-interactive mode)                       |

Retries only happen on CI. A local build runs each test once, as before.

## Non-interactive mode

When non-interactive, never ask the user or wait for an answer. Wherever the steps below ask or let the user choose, do this instead:

- Step 1: configure every build tool detected.
- Step 3: replace an existing retry mechanism as described in `references/<tool>.md`, and say so in the pull request.
- Step 4: when no CI provider is found, use `CI` and say in the pull request that it is a guess.
- Step 5: show the values, then go on.
- Step 7: commit on a new local branch, with the pull request title as the commit subject and the description as its body. Show the diff, branch, title and description, then stop: push nothing and create no pull request.

## 1. Detect the build tools

If a Git URL was given, clone it into a scratch directory and work there. If a folder was given, work in it, but look up to the repository root for the CI pipelines (step 4) and the contribution rules (step 7).

Look for these markers at the root, then in sub-directories (skip `node_modules`, `build`, `target`, `bazel-*`, `.venv` and other generated directories):

| Marker                                                            | Tool   | Reference   |
| ----------------------------------------------------------------- | ------ | ----------- |
| `settings.gradle(.kts)`, `build.gradle(.kts)`                     | Gradle | `gradle.md` |
| `pom.xml`                                                         | Maven  | `maven.md`  |
| `build.sbt`                                                       | sbt    | `sbt.md`    |
| `package.json` with a `test` script or a Jest, Mocha or Cypress dependency | npm | `npm.md` |
| `pyproject.toml`, `setup.cfg`, `pytest.ini`, `tox.ini` or `requirements*.txt`, with pytest tests | Python | `python.md` |
| `MODULE.bazel`, `WORKSPACE`, `WORKSPACE.bazel`                    | Bazel  | `bazel.md`  |

A nested `pom.xml`, `build.gradle(.kts)` or `settings.gradle(.kts)` that belongs to a build found higher up (a module, an included build such as `build-logic`) is part of it, not a separate build.

Tell the user which build tools were found, where, and by which marker. Unless non-interactive, ask which ones to configure, all by default.

## 2. Check the requirements

For each build, inspect the code and skip the build, saying why, if any of these is true:

- It is not connected to Develocity (see `references/<tool>.md`). Point to the `develocity-onboarding` skill.
- It uses the Gradle Enterprise plugin or extension instead of Develocity.
- The plugin, extension, agent or test framework is below the minimum version in `references/<tool>.md`. Say which upgrade would unblock it.
- It has no tests.

Stop when no build is left.

## 3. Existing retry mechanisms

Look for a retry mechanism the build already has: `references/<tool>.md` lists what to look for and how to reconcile it.
Tell the user what was found and, unless non-interactive, ask before replacing it. When the user wants to keep it, leave that build alone and say so in the pull request.

## 4. CI condition

Retries only happen on CI. Unless given as an input, reuse the environment variable the Develocity configuration already checks, e.g. the one behind `isCI` in `settings.gradle.kts`, in `backgroundBuildScanUpload` in `.mvn/develocity.xml`, in `isCI` in `build.sbt`, or in the CI tag of `develocity.config.js`. Reuse the variable name, not the value: a `val` in a settings file cannot be read from a build script.
Bazel has no variable: CI is whatever passes `--config=ci` (`references/bazel.md`).

When there is none, infer the CI provider from the repository (`.github/workflows/`, `Jenkinsfile`, `.gitlab-ci.yml`, ...) and take its variable from `references/ci-providers.md`. With several providers, the check is an OR of their variables.
When no provider can be identified, ask the user. Fall back to `CI` when they do not know, and say in the pull request that it is a guess.

From here on, `<CI_VAR>` stands for that check. Test for presence, never for a value.

## 5. Share the inputs

After a horizontal rule (`---`), show exactly:

```
- Build tools: <tool (path)>, ...
- Retrying failed tests up to <max retries> times, on CI only (<CI_VAR>, `--config=ci` for Bazel)
- A test that passes on retry <passes | fails> the build
```

Add a line per existing retry mechanism replaced, and per build or module skipped with the reason (e.g. TestNG under Maven).
Unless non-interactive, let the user change these values before going on.

## 6. Configure and verify

For each build:

### 6.1 Configure

Apply the configuration from `references/<tool>.md` with the inputs.

Keep the diff minimal: configure each build once, in the one shared place that reaches all its tests, never module by module when such a place exists. Touch a module only to remove a retry mechanism it has, or when no shared place reaches it. Do not reformat, reorder or reword anything else. The shared place:

- the root build file, else the convention plugin every project with tests applies, as `references/gradle.md` decides (Gradle)
- the parent POM every module inherits from, usually the root `pom.xml` (Maven)
- the `ThisBuild` settings in `build.sbt` (sbt)
- the test runner configuration file the project already has (npm)
- the place the project already declares its test dependencies and pytest options (Python)
- `.bazelrc`, and the CI command that runs `bazel test` (Bazel)

Configure every test task, goal or target, not only the default one, e.g. Gradle `integrationTest` and Maven Failsafe too.
When fail on flaky tests is asked for and `references/<tool>.md` says the tool cannot do it, tell the user, and say so in the pull request.

### 6.2 Verify

Prove the retry works with a temporary flaky test: it fails on its first attempt and passes on the next, as shown in `references/<tool>.md`. Put one next to the existing tests, in their language and framework, for each kind of test task (e.g. Gradle `test` and `integrationTest`, Surefire and Failsafe) and each test framework the build uses, one module each.

Install the dependencies first, as CI does (`npm ci`, a virtual environment with the test requirements, ...).
The builds publish Build Scans with the access key the developer already has: Gradle reads `~/.gradle/develocity/keys.properties`, Maven `~/.m2/.develocity/keys.properties`, the others only `DEVELOCITY_ACCESS_KEY` (Bazel: the developer's git-ignored `develocity.bazelrc`). When none is set, ask the user to set it, never for its value; non-interactive, verify from the console only and say so in the pull request. Never write a key to a file, and never show output that could hold one.

Run the tests of that module, as shown in `references/<tool>.md`, starting from a clean state each time (the marker removed):

1. With `<CI_VAR>` set: the test is retried and reported as flaky. The build passes, or fails when fail on flaky tests is on. Take the Build Scan link from the output.
2. Without `<CI_VAR>`: the test is not retried and the build fails.

When fail on flaky tests is on, both runs fail: tell them apart with the lines given in `references/<tool>.md`, and with the API below.

With API access (a key with the "Access build data via the API" permission), confirm the flaky outcome on the server: `GET <server>/api/tests/build/<Build Scan ID>?testOutcomes=flaky`, with the key as a bearer token sent through stdin (`printf 'Authorization: Bearer %s\n' "$KEY" | curl -s -H @- ...`), lists the temporary test: grep the response for its class name, as the nesting depends on the framework. Without API access (no key, an invalid one, no permission), verify from the local test reports and the console instead, as `references/<tool>.md` shows, and say so in the pull request. In every case, the same test passing with `<CI_VAR>` and failing without it shows the retry happened.

When a run does not behave as expected, fix the configuration and run again. When the build tool is not available locally, say so in the pull request instead of claiming it was checked.

Then, before moving to the next build, delete the temporary test, its marker and its build outputs when they are not git-ignored, and check `git status`: only configuration files are left to commit.

Finally, run the build's usual test command once with `<CI_VAR>` set and once without (e.g. `./gradlew check`, `./mvnw verify`): both pass.

## 7. Pull request

Never commit on the default or integration branch. Use the repository's branch naming, else `enable-test-retry` (`enable-test-retry-<folder>` for a folder input). Title, also the commit subject: `Enable test retry on CI to detect flaky tests`. Read the target's pull request template, `CONTRIBUTING.md` and `AI_POLICY.md` first, and follow them: title linting, a tracker, a DCO sign-off (`git commit -s`). When they ask for a tracking reference and none was given, offer to file one, show its title and body, and wait.

Keep the description short:

```
Retries failed tests on CI, so flaky tests show up in Develocity.

- <build tool (path)>: <file changed>, up to <N> retries on CI (<CI_VAR>)
- <existing retry mechanism replaced, one line each>
- A test that passes on retry <passes | fails> the build

Checked with a temporary flaky test, not part of this change:
- <build tool>: retried and reported as flaky on CI (<Build Scan link>), not retried locally
```

Add what could not be done, e.g. fail on flaky tests not supported by a tool, a build tool not available locally, a CI variable that is a guess, a build skipped. Nothing else.

Show the user the diff, branch, title and description, and push and create the pull request only once they agree.
Then wait for the checks, as in the `develocity-onboarding` skill: fix what the change broke, and report the rest.

## Rules

- Never keep the temporary flaky test or its marker in a commit.
- Retries never apply to local builds.
- Never print an access key or write it to a file.
- Nothing is pushed or created remotely without the user seeing it first.
