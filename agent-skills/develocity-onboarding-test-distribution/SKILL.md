---
name: develocity-onboarding-test-distribution
description: Enables Develocity Test Distribution on a Gradle or Maven project that is already connected to Develocity. Picks the test tasks or goals worth distributing from a baseline Build Scan, enables Test Distribution on them iteratively, a few at a time, checks the time saved after each step, and eventually opens a pull request. Use when asked to enable or set up Test Distribution.
license: Apache-2.0
compatibility: Needs git, curl and network access to the Develocity server. The GitHub CLI (gh) is optional; it is only used for GitHub repositories.
---

# Develocity Test Distribution

Enable Test Distribution (TD) on a project and hand the result over as a pull request.

Manual: https://docs.develocity.ai/test-distribution/

Build tool specifics live in `references/<tool>.md` (`gradle.md`, `maven.md`). Read only the one the project needs.
Develocity API access lives in `references/develocity.md`: make every API call as shown in its "Call the API" section, or its "Test with a local server" section when the request has `with-localhost-develocity`.
The snippets in `references/` are examples: never copy their comments into the project.

## Inputs

| Input                                | Default                                                           | Example                                                            |
| ------------------------------------ | ----------------------------------------------------------------- | ------------------------------------------------------------------ |
| Repository                           | the current directory                                             | a local path or a Git URL (cloned to a scratch directory)          |
| Verification task                    | `check` (Gradle), `verify` (Maven)                                | 'integrationTest'                                                  |
| Tasks                                | the `<ELIGIBLE_TASKS>` tasks of the baseline, else all test tasks | a given list of tasks or all test tasks                            |
| Skip verification                    | no                                                                | yes (enables TD without capturing a baseline or running any build) |
| Non-interactive                      | no                                                                | yes (never asks, see Non-interactive mode)                         |
| Local executors                      | not limited                                                       | N (applies globally)                                               |
| Remote executors                     | not limited                                                       | N (applies globally)                                               |
| Enable condition                     | `true`                                                            | `only on CI` (applies globally)                                    |
| `localOnly` patterns                 | none                                                              | `*IntegrationTest` (applies globally)                              |
| Capability requirements              | none                                                              | `os=windows` (applies globally)                                    |
| `<ELIGIBLE_TASKS>`                   | serial test time > 60s, spread over at least 5 test classes       | serial test time > 5m, spread over at least 3 test classes         |
| `<TASKS_TO_INTEGRATE_PER_ITERATION>` | 5                                                                 | N                                                                  |
| `<MAX_ITERATIONS>`                   | 10                                                                | N                                                                  |

"Task" below means a Gradle test task or a Maven Surefire/Failsafe goal execution.
The verification build runs the verification task with the build cache disabled, as shown in `references/<tool>.md`.
The scope is the set of tasks considered for Test Distribution. Without a baseline, it falls back to the Tasks input, else all test tasks.

## Non-interactive mode

When non-interactive, never ask the user or wait for an answer. Wherever the steps below ask or let the user choose, do this instead:

- Step 2: upgrade only when the request gives the Develocity server version, else keep the current version (stop if it is below the minimum).
- Run builds and API calls without waiting for agreement.
- Step 3.3: fall back to the Tasks input, else all test tasks, and skip verification from now on.
- Step 3.4: when the scope is empty, go to step 6 with the preparation only.
- Steps 4 and 5.1: show the values, then go on without asking or waiting, for the inputs and for every iteration.
- Rules: when local executors is 0, add no `localOnly` entry. Leave out the `localOnly` patterns input, and revert TD on a task that would need one (skipped). Say so in the pull request.
- Step 6: commit on a new local branch, with the pull request title as the commit subject and the description as its body. Show the diff, branch, title and description, then stop: push nothing and create no pull request.

## 1. Check the project requirements

Inspect the code to verify the requirements, stop and say why if any of these is true:

- The project is not connected to Develocity (see `references/<tool>.md`). Point to the `develocity-onboarding` skill.
- The project uses the Gradle Enterprise plugin or extension instead of Develocity. It is not supported.
- The build tool or Java version is below what [TD supports](https://docs.develocity.ai/test-distribution/#test-compatibility) (`references/<tool>.md`).

## 2. Plugin or extension version

If the Develocity plugin or extension is not the latest (`references/<tool>.md`), say an upgrade is recommended and ask for the Develocity server version.
Upgrade to the latest version compatible with it (`references/<tool>.md`).

If the user declines and the version is below the minimum in `references/<tool>.md`, stop.

## 3. Baseline

When verification is skipped, skip this step: the scope falls back to the Tasks input, else all test tasks.

The baseline is the project as it is before the skill, including any task that already has TD.

1. Verify the Develocity API can be accessed (`references/develocity.md`). 
   If not:
    - tell the user the status code, and that setting the key for this server in `DEVELOCITY_ACCESS_KEY` or the keys file, then running the skill again, brings verification back
    - do not capture a baseline, fall back to the Tasks input, else all test tasks, and skip verification from now on
2. Show the user the verification build command, tagged `td-baseline`, and run it once they agree.
3. If a test fails: 
   - tell the user which ones
   - ask the user to fix them and to confirm when it is done, then run the verification build command again. If they would rather not, fall back to the Tasks input, else all test tasks, and skip verification from now on.
4. Otherwise take the Build Scan ID from the output and read the test performance (`references/<tool>.md`).
   - If it can be read, the scope is the `<ELIGIBLE_TASKS>` tasks, unless a list or all test tasks were given. Leave out tasks that already have TD (`testAcceleration.testDistribution.usageStatus` is `enabled`). `serialExecutionTime` is in milliseconds; the class count is `tests.testClassesCount`. Sort them longest first. If the scope is empty, tell the user and ask for a list; without one, go to step 6 with the preparation only.
   - Else, fall back to the Tasks input, else all test tasks, and skip verification from now on.

## 4. Share the inputs

Do not list every input. After a horizontal rule (`---`), show exactly:

```
- Enabling Test Distribution on test tasks matching <ELIGIBLE_TASKS>
- Enabling <TASKS_TO_INTEGRATE_PER_ITERATION> test task per iteration with a maximum of <MAX_ITERATIONS> iterations
```

When the scope is the Tasks input or all test tasks, the first line names them instead of `<ELIGIBLE_TASKS>`, and says why when it fell back to them (verification skipped, API not accessible, failing tests, test performance not readable).

When a baseline was captured, add after another horizontal rule a table of the eligible tasks with their baseline duration, longest first.

Do not show the iterations here. Unless non-interactive, let the user change these values before going on.

## 5. Iterations

An iteration takes the next `<TASKS_TO_INTEGRATE_PER_ITERATION>` tasks of the scope, longest first when there is a baseline, else in the order the user gave (or in alphabetical order when all test tasks are selected). Iterations are numbered from 1.
When verification is skipped, a single iteration takes the whole scope.

They end when the scope is done, after `<MAX_ITERATIONS>`, or when the user stops. The cap does not apply to the iteration that follows skipping verification (5.3). Stopping before the first one keeps only the preparation done so far (plugin or extension upgrade) and goes to step 6 without enabling TD on any task.

### 5.1 Share the scope

After a horizontal rule (`---`), show the iteration number and its tasks (numbered), and let the user edit them (e.g. remove or reorder tasks by their number) or stop.
Unless non-interactive, ask before every iteration and wait for the answer, even when an earlier answer seemed to cover it.

### 5.2 Enable TD

For each task of the iteration:

#### 5.2.1 Verify requirements

Inspect the code to verify the requirements on each task, skip the task if any of these is true:
  - The test plugin is below what [TD supports](https://docs.develocity.ai/test-distribution/#test-compatibility) (`references/<tool>.md`).
  - The test doesn't use a [compatible](https://docs.develocity.ai/test-distribution/#frameworks_and_languages) engine.

#### 5.2.2 Apply configuration

If TD is already enabled on the task, skip it (skipped).
Keep the TD settings the task already has, e.g. `localOnly` or `remoteOnly`: never remove or change them.

Set up the JUnit Platform if not already done, as shown in `references/<tool>.md`.

Enable TD on the task with the following settings:
- `enabled` set to `true` (Maven: through the `td.enabled` property, see `references/maven.md`)
- local and remote executors, when given
- `localOnly` patterns when given
- requirements when given

Configure each task in its own project or module, never in a place shared with other tasks.

[Quarkus application tests](https://docs.develocity.ai/test-distribution/#quarkus_application_tests): when a task runs `@QuarkusTest` classes, add the Quarkus configuration, unless the `localOnly` patterns exclude them.
Classes annotated with `io.quarkus.test.junit.QuarkusIntegrationTest` are not distributed: add the annotation to `localOnly`.
Quarkus below 3.31.1 is not supported: make its `@QuarkusTest` classes `localOnly` too, and say so in the pull request.

### 5.3 Verify

Skip this when verification is skipped, or when TD was enabled on no task of this iteration (go to 5.4).
The checks below only cover the tasks TD was enabled on in this iteration, and in previous ones for the time comparison.
To run the tests on agents whenever there are some, set `remoteExecutionPreferred` to `true` on these tasks while verifying (`references/<tool>.md`), unless they already set it. Step 6 removes it.

1. Run the verification build tagged `td-exp<n>`, with `n` the iteration number. If it runs longer than 3 times the baseline build, stop it and do not run it again: no agent ran the tests (see 5.3.2).
2. Take the Build Scan ID from the output and read the test performance (`references/<tool>.md`).
   No agent ran the tests when `usageStatus` is `enabled` and `remoteTestClassesCount` is 0 or null on any task TD was enabled on in this iteration that has classes left to distribute (not all `localOnly`), or when the output shows a TD error (authentication, missing "Use Test Distribution" permission, WebSocket connection, no executor available), or when the build was stopped for running too long. Then:
   - Tell the user that no agent ran the tests and provide possible reasons (e.g., no connected agents, missing capabilities, TD errors).
   - Inspect the TD agent configuration (`references/develocity.md`) and share with the user the available agents and their capabilities.
   - When the build completed, apply 5.3.4 and 5.3.5 to the tasks of this iteration that ran tests on agents. On a re-run, only repeat 5.3.4 and 5.3.5.
   - Skip verification from now on; the scope stays as it is. TD stays on the other tasks of this iteration, unverified; unless 5.3.5 stopped the iterations, the rest of the scope is enabled in one more iteration.
3. Among those tasks, one with `usageStatus` `disabled` has a configuration problem, and `unavailable` an old plugin or extension or an error in the output: fix it and run again. If it cannot be fixed, revert TD on the task (skipped).
4. If a test fails, fix it using the [troubleshooting guide](https://docs.develocity.ai/test-distribution/#dealing_with_common_problems), mainly [classes sharing static state](https://docs.develocity.ai/test-distribution/#classes-sharing-static-state) and [tests reading files from `src/test/resources`](https://docs.develocity.ai/test-distribution/#tests_reading_files_from_src_test_resources), or your best judgement. If it cannot be fixed, add the class to the task's `localOnly` patterns. If most of a task's classes end up `localOnly`, revert TD on it (skipped). Run again.
5. Read the test performance as in step 5.3.2. For each task the skill enabled TD on, those of previous iterations included, compare `wallClockExecutionTime` with the baseline: the difference in %. If no time is saved on a task, revert all changes made on it, tell the user, and stop the iterations.

### 5.4 Share the results

Show every task processed so far, across all iterations: status (TD enabled, not verified, skipped with the reason, reverted because no time was saved), wall clock time and difference with the baseline, `n/a` when there is no value.

## 6. Pull request

When nothing is left to change, e.g. the only task was reverted because no time was saved, tell the user that nothing was changed and why, and stop without a pull request.

Remove the `remoteExecutionPreferred` settings added in step 5.3. Replace `enabled` = `true` with the enable condition, when one was given (Maven: in the `td.enabled` property, see `references/maven.md`). When TD ended up on every test task with a similar configuration, move the common part to the shared place shown in `references/<tool>.md`, and keep what differs in the project or module of the task. Then run the load check from `references/<tool>.md`.
Never commit on the default branch. Follow the target's pull request template and `CONTRIBUTING.md`.

The description has:

- a table of the tasks with TD enabled: name, baseline duration, test class count (only when a subset of the classes is distributed); `n/a` where there is no value
- the other changes: plugin or extension upgrade, JUnit Platform, test class fixes, `localOnly` entries
- the decisions taken: tasks reverted and why, the iteration size, Quarkus, verification skipped and why
- the number of iterations and why they stopped: scope done, `<MAX_ITERATIONS>` reached, no time saved on a task (reverted), or the user asked to stop
- the results of step 5.4, folded, with the Build Scan links:

  ```
  <details><summary>Iterations</summary>

  | Iteration | Task | Status | Wall clock time | Difference |
  | --- | --- | --- | --- | --- |

  </details>
  ```
- the result of the agents check, when it ran
- when TD was not enabled on any task, the reason and that TD is only prepared
- next steps:
  - when no agent ran the tests, or verification was skipped: create an access key for a user with the "Use Test Distribution" permission, and make sure an agent with the required capabilities is running
  - when tasks of the scope are left: run this skill again

Show the user the diff, branch, title and description, and create the pull request only once they agree.

## Rules

- When local executors is 0, a `localOnly` entry is an error for TD. Whenever one would be added (input, test fix, Quarkus), tell the user and ask what to change.
- Never print an access key or write it to a file.
- Nothing is pushed or created remotely without the user seeing it first.
