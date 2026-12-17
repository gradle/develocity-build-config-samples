# develocity-onboarding-test-retry

An agent skill, in the [Agent Skills](https://agentskills.io) format, that enables test retry on a
project, and opens a pull request. A test that fails, then passes on retry, shows up as flaky in Develocity.

Gradle, Maven, sbt, npm (Jest, Mocha, Cypress), Python (pytest), Bazel.

Prerequisite: the project is connected to Develocity. If it is not, use the [`develocity-onboarding`](../develocity-onboarding) skill first, or for Python follow the [Develocity Python agent documentation](https://docs.develocity.ai/python/current/python-agent/).

## Install

Put the skill directory in your agent's skills directory, with the `develocity-onboarding-shared` directory next to it: the skill reads its shared references and scripts from there. The examples use Claude Code's (`~/.claude/skills`); other agents read skills from their own location, see their documentation. To install all the skills at once, see [`../README.md`](../README.md).

From a clone of this repository, symlink both. The links follow the checkout, so pulling updates the skill:

```bash
for name in develocity-onboarding-test-retry develocity-onboarding-shared; do
  ln -sfn "$(git rev-parse --show-toplevel)/agent-skills/$name" ~/.claude/skills/"$name"
done
```

Without cloning, download just these two directories. Run it again to update; a failed download leaves the installed skill as it was:

```bash
mkdir -p ~/.claude/skills && tmp=$(mktemp -d) && \
  curl -fsSL https://codeload.github.com/gradle/develocity-build-config-samples/tar.gz/main \
  | tar -xz -C "$tmp" --strip-components=2 \
    develocity-build-config-samples-main/agent-skills/develocity-onboarding-test-retry \
    develocity-build-config-samples-main/agent-skills/develocity-onboarding-shared && \
  for name in develocity-onboarding-test-retry develocity-onboarding-shared; do
    rm -rf ~/.claude/skills/"$name" && mv "$tmp/$name" ~/.claude/skills/
  done && rmdir "$tmp"
```

## Use

```
Enable test retry on this project
```

With inputs:

```
Enable test retry on https://github.com/acme/widget, with 3 retries, failing the build on flaky tests
```

## Inputs

All optional. With `Interactive: no` (non-interactive), the skill never asks, and stops before pushing anything.

| Input               | Default                                                                            | Example                                                   |
| ------------------- | ---------------------------------------------------------------------------------- | --------------------------------------------------------- |
| Repository          | the current directory                                                              | a local path or a Git URL (cloned to a scratch directory) |
| Max retries         | 2                                                                                  | N                                                         |
| Fail on flaky tests | no: a test that passes on retry passes the build                                   | yes                                                       |
| CI condition        | the one the Develocity configuration already uses, else the CI provider's variable | `GITHUB_ACTIONS`                                          |
| Tracking reference  | none                                                                               | an issue or JIRA URL the pull request must cite           |
| Interactive         | yes                                                                                | no                                                        |

## Process

1. Detect the builds and tell you which ones were found
2. Check each build is connected to Develocity, with versions that support retries
3. Find retry mechanisms each build already has (`develocity.testRetry`, `org.gradle.test-retry`, Surefire's `rerunFailingTestsCount`, `pytest-rerunfailures`, ...). A build that already retries its tests is left unchanged and reported as already configured: mechanism, retries, CI condition, fail on flaky tests
4. Pick the CI condition, so retries only happen on CI
5. Configure every test task where the project already configures its tests (convention plugin, parent POM, ...), then check it with a temporary flaky test: retried and flaky on CI, not retried locally. The test is deleted afterwards
6. Open the pull request, once you have seen it

## Not tested yet

The skill says so in the pull request when it takes one of these paths:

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

## Output

A pull request to review, with the retry configuration of each build, on CI only.

| Tool   | Retry                                                           | Fail on flaky tests      |
| ------ | --------------------------------------------------------------- | ------------------------ |
| Gradle | `develocity.testRetry` on every `Test` task                     | yes                      |
| Maven  | Surefire and Failsafe `rerunFailingTestsCount`, in a CI profile | yes (`failOnFlakeCount`) |
| sbt    | `develocityConfiguration` `testRetry`                           | yes                      |
| npm    | Jest `retryTimes`, Mocha and Cypress `retries`                  | Cypress 13.4+, untested  |
| Python | pytest-retry                                                    | no                       |
| Bazel  | `--flaky_test_attempts` under `--config=test-retry`             | no                       |
