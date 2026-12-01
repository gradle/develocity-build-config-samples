# develocity-onboarding-test-retry

An agent skill, in the [Agent Skills](https://agentskills.io) format, that enables test retry on a
project, and opens a pull request. A test that fails, then passes on retry, shows up as flaky in Develocity.

Gradle, Maven, sbt, npm (Jest, Mocha, Cypress), Python (pytest), Bazel.

Prerequisite: the project is connected to Develocity. If it is not, use the [`develocity-onboarding`](../develocity-onboarding) skill first.

## Install

```bash
ln -s "$(git rev-parse --show-toplevel)/agent-skills/develocity-onboarding-test-retry" \
  ~/.claude/skills/develocity-onboarding-test-retry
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

All optional. Non-interactive, the skill never asks, and stops before pushing anything.

| Input               | Default                                                                            | Example                                                   |
| ------------------- | ---------------------------------------------------------------------------------- | --------------------------------------------------------- |
| Repository          | the current directory                                                              | a local path or a Git URL (cloned to a scratch directory) |
| Max retries         | 2                                                                                  | N                                                         |
| Fail on flaky tests | no: a test that passes on retry passes the build                                   | yes                                                       |
| CI condition        | the one the Develocity configuration already uses, else the CI provider's variable | `GITHUB_ACTIONS`                                          |
| Tracking reference  | none                                                                               | an issue or ticket the pull request must cite             |
| Non-interactive     | no                                                                                 | yes                                                       |

## Process

1. Detect the build tools and tell you which ones were found
2. Check each build tool is connected to Develocity, with versions that support retries
3. Find retry mechanisms each build tool already has (`org.gradle.test-retry`, Surefire's `rerunFailingTestsCount`, `pytest-rerunfailures`, ...) and offer to replace them
4. Pick the CI condition, so retries only happen on CI
5. Configure every test task where the project already configures its tests (convention plugin, parent POM, ...), then check it with a temporary flaky test: retried and flaky on CI, not retried locally. The test is deleted afterwards
6. Open the pull request, once you have seen it

## Output

A pull request to review, with the retry configuration of each build tool, on CI only.

| Tool   | Retry                                                       | Fail on flaky tests |
| ------ | ----------------------------------------------------------- | ------------------- |
| Gradle | `develocity.testRetry` on every `Test` task                 | yes                 |
| Maven  | Surefire and Failsafe `rerunFailingTestsCount`, in a CI profile | yes (`failOnFlakeCount`) |
| sbt    | `develocityConfiguration` `testRetry`                       | yes                 |
| npm    | Jest `retryTimes`, Mocha and Cypress `retries`              | no                  |
| Python | pytest-retry                                                | no                  |
| Bazel  | `--flaky_test_attempts` under `--config=ci`                 | no                  |
