---
name: develocity-onboarding-test-distribution
description: Enables Develocity Test Distribution on a Gradle or Maven project that is already connected to Develocity. Picks the test tasks or goals worth distributing from a baseline Build Scan, enables Test Distribution on them iteratively, a few at a time, checks the time saved after each step, and eventually opens a pull request. Use when asked to enable or set up Test Distribution.
license: Apache-2.0
compatibility: Needs git, bash (Git Bash or WSL on Windows), curl and network access to the Develocity server, with an access key that can access build data via the API. The GitHub CLI (gh) is optional; it is only used for GitHub repositories. Needs the develocity-onboarding-shared folder installed next to it.
---

# Develocity Test Distribution

Enable Test Distribution (TD) on a project and hand the result over as a pull request.

Manual: https://docs.develocity.ai/test-distribution/

Build tool specifics live in `references/<tool>.md` (`gradle.md`, `maven.md`). Read only the one the project needs.
Make every API call as `shared/references/develocity-api.md` says; the TD calls are in `references/develocity.md`.
The snippets in `references/` are examples: never copy their comments into the project.

## Shared

This skill uses the shared folder `develocity-onboarding-shared`, installed next to this skill's directory: `shared/<file>` below means `../develocity-onboarding-shared/<file>` from this skill's directory. If it is missing, stop and give the install command of this skill's README. Read `shared/references/rules.md` before the first step: its rules hold throughout. When a step points to a shared file, read that file before doing the step: the step is not done without it.

## Inputs

| Input                                | Default                                                           | Example                                                              |
| ------------------------------------ | ----------------------------------------------------------------- | -------------------------------------------------------------------- |
| Repository                           | the current directory                                             | a local path or a Git URL (cloned to a scratch directory)            |
| Verification task                    | `check` (Gradle), `verify` (Maven)                                | `integrationTest`                                                    |
| Tasks                                | the `<ELIGIBLE_TASKS>` tasks of the baseline, else all test tasks | a given list of tasks or all test tasks                              |
| Skip verification                    | no                                                                | yes (enables TD without a baseline; no test runs, only a load check) |
| Tracking reference                   | none                                                              | an issue, JIRA ticket or other URL the pull request must cite        |
| Interactive                          | yes (asks until the iterations start, see Interactive mode)       | no (non-interactive: never asks, see Interactive mode)               |
| Local executors                      | not limited                                                       | N (applies globally)                                                 |
| Remote executors                     | not limited                                                       | N (applies globally)                                                 |
| Enable condition                     | `true`                                                            | `only on CI` (applies globally)                                      |
| `localOnly` patterns                 | none                                                              | `*IntegrationTest` (applies globally)                                |
| Capability requirements              | none                                                              | `os=windows` (applies globally)                                      |
| `<ELIGIBLE_TASKS>`                   | serial test time > 60s, spread over at least 5 test classes       | serial test time > 5m, spread over at least 3 test classes           |
| `<TASKS_TO_INTEGRATE_PER_ITERATION>` | 5                                                                 | N                                                                    |
| `<MAX_ITERATIONS>`                   | 10                                                                | N                                                                    |

"Task" below means a Gradle test task or a Maven Surefire/Failsafe goal execution.
The verification build runs the verification task with the build cache disabled, as shown in `references/<tool>.md`, plus the tasks of the Tasks input it does not run.

With the enable condition `only on CI`, `<CI_VAR>` is the environment variable the Develocity configuration already checks (e.g. behind `isCI` in `settings.gradle.kts`, or in `backgroundBuildScanUpload` in `.mvn/develocity.xml`), else the variable of the CI provider found in the repository (`.github/workflows/`, `Jenkinsfile`, `.gitlab-ci.yml`, ...), from `shared/references/ci-providers.md`, an OR of them with several providers. For a provider not in that file, take a variable from its predefined-variables documentation that is always set and unique to it. When no provider can be identified, ask the user before step 4; fall back to `CI` when they do not know, and say in the pull request that it is a guess. Test for presence, never for a value, and name the variable in the pull request.
The scope is the set of tasks considered for Test Distribution. Without a baseline, it falls back to the Tasks input, else all test tasks.

Every verification build has its own tag: `td-<run>-baseline-<k>` and `td-<run>-exp<n>-<k>`, where `<run>` is unique to this run of the skill (e.g. `date +%s` at its start), so another run on the same server never matches, and `<k>` counts the runs of that build from 1 (a rerun after a fix, after turning PTS off, or to check a one-task iteration), so a rerun never reads the previous one. Find each build through the API by its tag (`references/develocity.md`), never from the build output, which may hold no Build Scan link or result: take whether it failed from `hasFailed`, its duration from `buildDuration`, and the test performance by its ID. The output only adds the TD errors it logs (authentication, missing "Use Test Distribution" permission, WebSocket connection). A "No matching primary executors found, falling back to local executors" line, or a "Wait timeout ... exceeded while waiting for test executors" failure, is not one: it means the task ran locally, for a reason 5.3.2 tells from the pools.

When a build the skill looks up cannot be found (`references/develocity.md` says how long to look), or a call for it (its lookup or its test performance) still does not answer 200 after the retries of `shared/references/develocity-api.md` (e.g. a key revoked during the run), as follows. A verification build stopped for its time (5.3.1) is not looked up and keeps its own outcome, and other calls, such as the agent pools, keep their own handling.
- the baseline: stop and say why, and that the upgrade of step 2, if any, is left uncommitted for the user to keep or drop: with "build not found", the Build Scan did not reach the server (the build output says why, e.g. the user's key lacks "Publish Build Scans"); else the status code, with the message of `shared/references/develocity-api.md` for it
- a verification build: revert TD on the tasks of its iteration, with the changes made for them (skipped: build not found, or the status code), and stop the iterations: the tasks of earlier iterations keep TD, since they were verified, and step 6 goes on with them; in the first iteration no task keeps TD, which step 6 handles as it says. Run the verification build once more to confirm the revert (5.3.4): from now on, its exit code alone tells whether it passed, since the API is not read again. Tell the user why the iterations stopped, as for the baseline, and say it in the pull request

## Interactive mode

Interactive, ask only until the iterations start: step 4 is the last time the user is asked to choose before step 6. From step 5 until the step 6 confirmation, run every iteration without asking or waiting, showing the progress as it goes; the user can still interrupt to stop. Wherever a step there would ask, apply the non-interactive fallback below instead.

When not interactive, as `shared/references/interactive-mode.md` says, and:

- Enable condition `only on CI`: when no CI provider can be identified, use `CI` and say in the pull request that it is a guess.
- Step 2: upgrade without asking.
- Step 3.2: fall back to the Tasks input, else all test tasks, and skip verification from now on.
- Step 3.3: when the scope is empty, go to step 6 with the preparation only.
- Step 4: show the values, then go on without asking or waiting.
- Rules: when local executors is 0, add no `localOnly` entry. Leave out the `localOnly` patterns input, and revert TD on a task that would need one (skipped). Say so in the pull request.

## 1. Check the project requirements

Inspect the code to verify the requirements, stop and say why if any of these is true:

- The project is not connected to Develocity, or only to Gradle Enterprise (`shared/references/connected.md`, Gradle or Maven only).
- The project is connected only through an init script (Gradle). It is not supported.
- The build tool or Java version is below what [TD supports](https://docs.develocity.ai/test-distribution/#test-compatibility) (`references/<tool>.md`).
- The Develocity API cannot be accessed: check it as `shared/references/develocity-api.md` says, with the server URL of the project's configuration. The skill needs it to measure and verify every step. The check also gives the server version, used in step 2.

## 2. Plugin or extension version

Before any edit, check for uncommitted changes as `shared/references/uncommitted-changes.md` says. Going on means that step 6 stops before the commit when a file holds both the user's changes and the skill's.

Then, for step 6, keep a list of every file the skill edits or creates from here on, the upgrade below included. Before its first write to a file that exists, save the file as it is then with `git hash-object -w <file>` and note the blob id (user blob). After each of its writes to the file, save it again the same way (after blob, the latest replaces the previous one); before each later write, compare `git hash-object <file>` with that after blob: a mismatch means the user changed the file in between, handled like a conflict in step 6. Note a file it creates as created. A file of the list holds the user's changes when its user blob differs from its version in `HEAD`, or when it was untracked and the skill edited it (not a file the skill created).

If the Develocity plugin or extension is not the latest (`references/<tool>.md`), say an upgrade is recommended.
Upgrade to the latest version compatible with the server version of step 1 (`references/<tool>.md`).

If the user declines and the version is below the minimum in `references/<tool>.md`, stop.

At the end of this step, save each file of the list again with `git hash-object -w <file>` (base blob): when no task keeps TD, step 6 goes back to it, so the upgrade stays. A file the skill first writes after this step has its user blob as base blob.

## 3. Baseline

When verification is skipped, skip this step: the scope falls back to the Tasks input, else all test tasks.

The baseline is the project as it is before the skill, including any task that already has TD.

1. Show the user the verification build command, tagged `td-<run>-baseline-<k>`, and run it once they agree.
2. Find the build (`references/develocity.md`). If it failed and a test failed, or a test task does not run because something it depends on failed (e.g. a module that does not compile, whose tests are then missing from the scan):
   - tell the user what failed
   - ask the user to fix it and to confirm when it is done, then run the verification build command again. If they would rather not, fall back to the Tasks input, else all test tasks, and skip verification from now on.

   Other failures, e.g. a lint or static analysis task, do not affect the measurement: go on, and mention them in the pull request.
3. Otherwise read the test performance of the build (`references/<tool>.md`).
   - If it can be read, the scope is the `<ELIGIBLE_TASKS>` tasks, unless a list or all test tasks were given. Leave out tasks that already have TD: `testAcceleration.testDistribution.usageStatus` `enabled`, or a TD configuration in the build (one enabled only on CI reads `disabled` in a local baseline). `serialExecutionTime` is in milliseconds; the class count is `tests.testClassesCount`. Sort them by `serialExecutionTime`, longest first. If the scope is empty, tell the user and ask for a list; without one, go to step 6 with the preparation only.
   - Else, stop as for a baseline that cannot be found (above), with "test performance not readable" and the status code as the reason.
   - Predictive Test Selection (PTS) runs a different subset of the tests in each build, which skews both the scope and every comparison. When a task's `testAcceleration.predictiveTestSelection.usage.status` is `enabled`, turn PTS off for every verification build: through the project's own switch when its configuration reads one (a Gradle property, a system property, an environment variable), else by setting it to `false` on those tasks while verifying (`references/<tool>.md`), which step 6 removes. Run the baseline again, and check the status does not read `enabled` in any verification build. When it still does, skip verification from now on, with "PTS could not be turned off" as the reason. `unavailable` (an old plugin or extension, or an error) needs nothing: mention it in the pull request.

## 4. Share the inputs

Do not list every input. After a horizontal rule (`---`), show exactly:

```
- Enabling Test Distribution on test tasks matching <ELIGIBLE_TASKS>
- Enabling <TASKS_TO_INTEGRATE_PER_ITERATION> test tasks per iteration with a maximum of <MAX_ITERATIONS> iterations
```

With the enable condition `only on CI`, add a line `- Enabling it only when <CI_VAR> is set`.

When the scope is the Tasks input or all test tasks, the first line names them instead of `<ELIGIBLE_TASKS>`, and says why when it fell back to them (verification skipped, failing tests).

When a baseline was captured, add after another horizontal rule a table of the eligible tasks with their baseline serial execution time, longest first.

Do not show the iterations here. When interactive, let the user change these values, including the scope (e.g. remove or reorder tasks), or stop: this is the last question before step 6.

## 5. Iterations

An iteration takes the next `<TASKS_TO_INTEGRATE_PER_ITERATION>` tasks of the scope, by baseline serial execution time, longest first, when there is a baseline, else in the order the user gave (or in alphabetical order when all test tasks are selected). Iterations are numbered from 1.
When verification is skipped, a single iteration takes the whole scope.

They end when the scope is done, after `<MAX_ITERATIONS>`, or when the user stops. The cap does not apply to the iteration that follows skipping verification (5.3). Stopping before the first one keeps only the preparation done so far (plugin or extension upgrade) and goes to step 6 without enabling TD on any task.

### 5.1 Share the scope

After a horizontal rule (`---`), show the iteration number and its tasks (numbered), then go on without asking or waiting.

### 5.2 Enable TD

For each task of the iteration:

#### 5.2.1 Verify requirements

Inspect the code to verify the requirements on each task, skip the task if any of these is true:
  - The test plugin is below what [TD supports](https://docs.develocity.ai/test-distribution/#test-compatibility) (`references/<tool>.md`).
  - The test doesn't use a [compatible](https://docs.develocity.ai/test-distribution/#frameworks_and_languages) engine.

#### 5.2.2 Apply configuration

If the task already has a TD configuration, skip it (skipped): never remove or change it.

Set up the JUnit Platform if not already done, as shown in `references/<tool>.md`, TestNG tasks included. When verification is skipped, skip a task that needs the TestNG migration or the conversion of JUnit 4 categories to tags (skipped: needs verification): without a test run, nothing would catch a lost filter or engine.

Enable TD on the task with the following settings:
- `enabled` set to `true` (Maven: through the `td.enabled` property, see `references/maven.md`)
- local and remote executors, when given
- `localOnly` patterns when given
- requirements when given

Configure each task in its own project or module, never in a place shared with other tasks.

[Quarkus application tests](https://docs.develocity.ai/test-distribution/#quarkus_application_tests): when a task runs `@QuarkusTest` classes, add the Quarkus configuration, unless the `localOnly` patterns exclude them.
Classes annotated with `io.quarkus.test.junit.QuarkusIntegrationTest` are not distributed: add the annotation to `localOnly`, by its fully qualified class name.
Remote Quarkus execution needs Quarkus 3.31.1+ and the plugin or extension version in the Quarkus section of `references/<tool>.md`: below either, make the `@QuarkusTest` classes `localOnly` too, and say so in the pull request.

Reverting TD on a task undoes every change the skill made for it: its TD configuration, `remoteExecutionPreferred`, and the JUnit Platform change with the engines added, unless a task that keeps TD needs them. The PTS settings of step 3 stay until step 6, which removes them from every task. A shared change (the Maven `td.enabled` property and profiles, a Surefire provider dependency, JUnit dependencies in a shared place) is removed once no task that keeps TD needs it.

### 5.3 Verify

Skip this when verification is skipped, or when TD was enabled on no task of this iteration (go to 5.4).
The checks below cover the tasks TD was enabled on in this iteration, and in previous ones for the class count (5.3.2, 5.3.3) and the time comparison.
To run the tests on agents whenever there are some, set `remoteExecutionPreferred` to `true` on these tasks while verifying (`references/<tool>.md`), unless they already set it. Step 6 removes it.

1. Run the verification build tagged `td-<run>-exp<n>-<k>`, with `n` the iteration number. Stop it when it runs longer than 3 times the baseline build (`buildDuration`) plus the wait for agents of each task TD is enabled on, those of previous iterations included: TD waits up to the task's `waitTimeout` (Maven: `waitTimeoutInSeconds`), 30 seconds by default, before a task falls back to local executors, and Maven runs its goals one by one. Do not run it again: tests hung or ran too slowly. Revert TD on the tasks of this iteration (reverted: timeout), tell the user, stop the iterations and go to 5.4.
2. Find the build and read its test performance (`references/<tool>.md`). When it failed (`hasFailed`) with no failing test, on a non-test task the baseline passed (e.g. `spotless:check` on a file the skill changed), fix it and run again, at most 3 times; else revert TD on the tasks of this iteration (skipped: build failed). With remote executors 0, every task runs locally on purpose: skip the pool check and the no-agent path below. A task with TD, from this iteration or a previous one, that is missing from it, or ran fewer test classes than in the baseline, is handled in 5.3.3 only, unless no agent, or agents down for that task with local executors 0 (below), explains it: with local executors 0, TD fails such a task before any class runs; on Maven, with `--fail-at-end`, the goals after it in its module and in the modules that depend on it are then missing for that reason, and are not sent to 5.3.3 either. Any other task TD was enabled on in this iteration, with classes left to distribute (not all `localOnly`) and `usageStatus` `enabled`, ran on agents when its `remoteTestClassesCount` is above 0, else locally. A task that ran on agents keeps every check, the time check included. For a task that ran locally, tell why from the agent pools (`references/develocity.md`, agent configuration):
   - no pool has capacity, every pool with capacity has its agents down (`connectedAgents` 0 with `minimumSize` above 0, `references/develocity.md`), or the output shows a TD error (authentication, permission, connection): no agent
   - pools with the task's requirements plus `jdk=<major>` exist, but all have their agents down while another pool is up: agents down for that task (not verified; tell the user which pool to start); the next iterations are verified as usual
   - pools have capacity but none has the task's requirements plus `jdk=<major>`: capability mismatch of that task (tell the user which capability is missing), even when every task of the iteration has one; the next iterations are verified as usual
   - a pool with capacity has them: busy pool (not verified)

   When the pools cannot be read, a task ran locally also when the output shows, for it, "No matching primary executors found, falling back to local executors" or "Wait timeout ... exceeded while waiting for test executors" (with local executors 0, its classes are then missing, which no agent explains). Take one of the TD errors above (authentication, permission, connection), or every task of the iteration running locally, as no agent; a capability mismatch only when the pools show one; in a one-task iteration, run the build once more first: a second local run means no agent, a remote one a busy pool.

   When it is no agent:
   - Tell the user that no agent ran the tests and why, and share the available agents and their capabilities when they could be read.
   - From now on, skip the time check (5.3.5) and leave `remoteExecutionPreferred` out, so the tests run on local executors at once. The verification builds still run, with 5.3.3 and 5.3.4: TD stays on the tasks of this iteration, and the rest of the scope is enabled in one more iteration, verified the same way. These tasks are "TD enabled, not verified (no agent)".
   - With local executors 0, no test can run without agents: skip verification from now on instead.

   With local executors 0, a task with agents down cannot run either: it keeps TD, "TD enabled, not verified (agents down)", and is not sent to 5.3.3; its failure in later verification builds is expected, not a 5.3.4 case.
3. A task with `usageStatus` `disabled` has a configuration problem, and `unavailable` an old plugin or extension or an error in the output: fix it and run again. A task that is missing from the test performance, or ran fewer test classes than in the baseline (`tests.testClassesCount`, 0 included), is broken, e.g. by the JUnit Platform change: fix it and run again, at most 3 times per task, as in 5.3.4. If it cannot be fixed, revert TD on the task (skipped).
4. If a test fails, fix it using the [troubleshooting guide](https://docs.develocity.ai/test-distribution/#dealing_with_common_problems), mainly [classes sharing static state](https://docs.develocity.ai/test-distribution/#classes-sharing-static-state) and [tests reading files from `src/test/resources`](https://docs.develocity.ai/test-distribution/#tests_reading_files_from_src_test_resources), or your best judgement. If it cannot be fixed, add the class to the task's `localOnly` patterns. If most of a task's classes end up `localOnly`, revert TD on it (skipped). Run again, at most 3 times per task: then make the classes still failing `localOnly`, or revert TD on the task when most of them would be (skipped), and run once more. When they still fail locally, revert TD on the task, with the test changes made for it in this step: "skipped: tests fail on the JUnit Platform" when the skill changed the task's runner, else "skipped: tests still fail locally". The next verification build confirms the revert; when none is left, run one before step 6, so that no commit holds failing tests.
5. Read the test performance as in step 5.3.2. For each task the skill enabled TD on, those of previous iterations included, compare `wallClockExecutionTime` with the baseline: the difference in %, (baseline − this build) / baseline, positive when the task is faster, next to the time TD reports it saved (`testAcceleration.testDistribution.wallClockSavings`). Leave out a task whose `remoteTestClassesCount` is 0 or null in this build, after the checks of 5.3.3: it ran locally, so it is not verified, and TD stays on it. If the task is less than 5% faster than the baseline (a difference below +5%, a slower task included; the difference decides, not `wallClockSavings`), revert all changes made on it, tell the user, and stop the iterations.

### 5.4 Share the results

Show every task processed so far, across all iterations: status ("TD enabled"; "TD enabled, not verified" with the reason: busy pool, capability mismatch, agents down or no agent; "TD enabled, local executors only" when remote executors is 0; "skipped" with the reason; "reverted" because of a timeout or less than 5% faster), wall clock time, difference with the baseline (positive = faster) and TD savings, `n/a` when there is no value. A task not verified has no difference or savings: `n/a`, not 0, and say that the time check was skipped for it.

## 6. Pull request

When no task kept TD, undo the skill's changes since step 2, and only those, from the list kept since then: remove the skill's changes since step 2 from each file it edited: write its base and after blobs to temporary files with `git cat-file --filters --path=<file> <blob id>` (which keeps the file's line endings), then run `git merge-file -p <file> <after> <base>`. On exit 0, write the printed result to the file: it keeps what the user changed before and after the skill's edits (e.g. a test fixed in step 3.2), and the upgrade of step 2. Drop each file merged this way from the list, unless step 2 upgraded it. Above 0 (a conflict), or after a mismatch between two writes (step 2), leave the file as it is, name it, tell the user to remove the skill's changes from it, and stop before the commit. Delete each file it created. This removes the PTS settings of step 3 and `remoteExecutionPreferred` too, and only the upgrade of step 2 stays. Else, remove the `remoteExecutionPreferred` settings added in step 5.3, and the PTS settings added in step 3. When no task kept TD, no plugin or extension was upgraded in step 2, and the list is empty once the merged files are dropped and the created files deleted (the user's own changes are not the skill's), tell the user that nothing was changed and why (e.g. TD was enabled on a task, then reverted because it was less than 5% faster), and stop without a pull request. Replace `enabled` = `true` with the enable condition, when one was given (Maven: in the `td.enabled` property, see `references/maven.md`). When TD ended up on every test task with a similar configuration, move the common part to the shared place shown in `references/<tool>.md`, and keep what differs in the project or module of the task. Then run the load check from `references/<tool>.md`.
Open the pull request as `shared/references/pull-request.md` says, with what follows. When a file of the list holds the user's changes (step 2), stop before the commit, name the files, and let the user commit or split them: leaving one out could break the committed build (e.g. a parent POM without `td.enabled`). Default branch name: `enable-test-distribution`. Title, also the commit subject: `Enable Develocity Test Distribution`.

The description has:

- a table of the tasks with TD enabled: name, baseline serial execution time, test class count (only when a subset of the classes is distributed); `n/a` where there is no value
- the other changes: plugin or extension upgrade, JUnit Platform, test class fixes, `localOnly` entries
- the decisions taken: the CI variable of the enable condition and where it comes from, tasks reverted and why, the iteration size, Quarkus, verification skipped and why
- the number of iterations and why they stopped: scope done, `<MAX_ITERATIONS>` reached, a timeout or a task less than 5% faster (reverted), or the user asked to stop
- the results of step 5.4, folded, with the Build Scan links:

  ```
  <details><summary>Iterations</summary>

  | Iteration | Task | Status | Wall clock time | Difference | TD savings |
  | --- | --- | --- | --- | --- | --- |

  </details>
  ```
- the result of the agents check, when it ran
- when TD was not enabled on any task, the reason and that TD is only prepared
- the tasks of the scope left, reverted ones left out, ready to pass as the Tasks input of the next run
- next steps:
  - when no agent ran the tests, or verification was skipped: create an access key for a user with the "Use Test Distribution" permission, and make sure an agent with the required capabilities is running
  - when tasks of the scope are left: run this skill again, with them as the Tasks input, so the reverted tasks are not tried again

Then follow the checks as `shared/references/checks.md` says.

## Rules

The rules of `shared/references/rules.md` hold, and:

- When remote executors is 0, the tests never run on agents: set no `remoteExecutionPreferred`, skip the time check (5.3.5), and do not ask for agents in the pull request. The tasks are "TD enabled, local executors only".
- When local executors is 0, a `localOnly` entry is an error for TD. Whenever one would be added (input, test fix, Quarkus), tell the user and ask what to change. For the `localOnly` patterns input, ask before step 4.
