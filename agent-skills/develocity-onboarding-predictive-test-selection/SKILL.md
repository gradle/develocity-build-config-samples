---
name: develocity-onboarding-predictive-test-selection
description: Turns on Develocity Predictive Test Selection (PTS) for a Gradle or Maven repository that is already onboarded to Develocity. In simulate mode it inventories the test tasks and goals, sorts them into tests the build controls and tests against external infrastructure, fixes what keeps PTS from running on them, asks the server and reads the PTS Simulator's results, and reports how much PTS will do for each task. In enforce mode it opens a pull request that enables PTS for local builds and pull request builds, on unit tests and integration tests the build controls, and records which tests always run. Use when asked to set up, evaluate, simulate, check readiness for, or enable Predictive Test Selection or PTS.
license: Apache-2.0
compatibility: Needs git, bash, curl, network access, Java, and the repository's own Gradle or Maven build. jq turns the Simulator's numbers into a line per task; without it they are read by hand. The GitHub CLI (gh) is optional; it is only used for GitHub repositories.
---

# Develocity Predictive Test Selection

Get a repository that already publishes Build Scans ready for Predictive Test Selection, and turn it
on for the builds where fast feedback matters, on every test the build controls. Tests against
external infrastructure always run: PTS cannot see a change there. The server's data shows how much
PTS will do for each task; a task without enough history yet still gets PTS, and the report says when
it will start selecting.

PTS has no build-side simulation mode. The **Simulator** runs on the Develocity server: once the
license enables the Simulator or PTS, it replays every published Build Scan that has test results
and file fingerprints, and estimates what PTS would have skipped and which failures it would have
caught. So the skill works in two modes:

- **simulate** (default): sort the tests into what PTS may select and what must always run, fix what
  blocks PTS, ask the server, read the Simulator's numbers, and report. A pull request only when a
  blocker was fixed.
- **enforce**: a pull request that enables PTS for local builds and pull request builds, and records
  the decision on which tests always run. Main-branch, nightly, release and deploy builds keep running
  every test.

Reference files (read only the ones the run needs):

- `references/gradle.md`: versions, inventory, blocker fixes, the dry run, the enforce configuration and its checks
- `references/maven.md`: the same for Maven
- `references/selection-reasons.md`: what each line PTS prints means, and what to do about it
- `references/ci-providers.md`: each CI provider's environment variable and repository marker
- `references/simulator.md`: reading the Simulator's numbers from the API, what they say about each task, the UI links
- `scripts/pts-readiness.init.gradle`: the Gradle inventory
- `scripts/pts-simulation.sh` and `scripts/pts-readiness.jq`: the Simulator's numbers, one line per task

## Inputs

| Input | Required | Default |
| --- | --- | --- |
| Repository | no | the current working directory |
| Mode | no | `simulate`; `enforce` when the user asks to enable or turn on PTS |
| Test tasks or goals in scope | no | every supported one found in step 2 whose tests the build controls, confirmed by the user |
| Tracking reference | no | none; an issue, JIRA ticket or other URL the pull request must cite |

Notes
- The Develocity server URL is read from the existing configuration; do not ask for it.
- Never ask for, print, write or log an access key. The checks run with the user's own key, which
  the build tool and `scripts/pts-simulation.sh` read themselves and never show.
- If a repository URL was given instead of a local path, clone it into a scratch directory and work there.

## 1. Check the repository is onboarded

Detect the build tool: `settings.gradle(.kts)` or `build.gradle(.kts)` for Gradle, `pom.xml` for
Maven. For sbt, Bazel or npm, say PTS supports Gradle and Maven only, and stop.

Look for the Develocity configuration: the `com.gradle.develocity` plugin and its `develocity {}`
block, or `develocity-maven-extension` in `.mvn/extensions.xml` with `.mvn/develocity.xml`. Read the
server URL from it.

- **Nothing found**: stop, and point the user to the `develocity-onboarding` skill.
- **Gradle Enterprise only** (`com.gradle.enterprise`, `gradle-enterprise-maven-extension`): stop.
  Migrate first; `develocity-onboarding` does it.
- **PTS already configured** (a `predictiveTestSelection` block, a `<predictiveSelection>` block,
  `pts.enabled` in a CI command or `gradle.properties` / `.mvn/maven.config`): report where and for
  which builds, and ask whether to continue from there or stop.

Detect the CI providers from the repository's markers (`references/ci-providers.md`), and read the CI check the configuration already uses (`isCI` in the
settings file, the `backgroundBuildScanUpload` expression in `.mvn/develocity.xml`). `<CI_VAR>` below
is the variable of each detected provider. The PTS-off check must test every one of them, even when
the existing check misses one (a Jenkinsfile next to an `isCI` that tests only `CI`, which Jenkins
does not set). When no CI provider can be detected, ask the user which CI builds the repository;
never guess one.

## 2. Inventory the test tasks

Gradle: run the init script (`references/gradle.md`, *Inventory*). Maven: read the effective POM and
the test dependencies (`references/maven.md`, *Inventory*).

Then sort every task or goal by what its tests talk to:

| Kind | Looks like | PTS |
| --- | --- | --- |
| Unit | no I/O beyond the build's own files; Robolectric, mocks | on |
| Integration the build controls | Testcontainers, an embedded or in-memory database (H2, HSQLDB), WireMock, MockWebServer, a server the test starts, a database that is fresh for each test class | on: what it depends on is declared in the build, so a change to it is a change PTS sees |
| External infrastructure | live servers or shared databases the build does not start (staging, a cloud service, a shared test database), end-to-end suites | off: PTS cannot see a change there, and could skip a test that should fail |

The evidence: the inventory's `testLibs` (what is on the classpath), the task's name (`e2e`, `smoke`,
`acceptance`, `live`, `IT`), what the build passes it (`systemProperty`, `environment`, `-D` in CI
with a URL, a host or credentials), and test sources that name a host. A task can be mixed: its
classes against external infrastructure become **must-run** classes, which always run while PTS
selects the rest; a task whose tests are all against external infrastructure stays off. Android
instrumented tests, Maestro, Appium and other suites that are not a Gradle `Test` task or a Surefire or
Failsafe goal never run under PTS: list them as not PTS tasks, with nothing to change.

Show the user one row per task or goal: path, framework and engines, supported or not with the
reason, the kind with its evidence, and the must-run classes. Ask them to confirm every external and
every unclear one, and keep their answers: the enforce pull request records them (step 10).

## 3. Versions and blockers

Check every row in scope against the floors in the tool's reference, then these:

| Check | Action |
| --- | --- |
| Not on JUnit Platform: JUnit 4 or TestNG run natively | fix |
| Cucumber without the Cucumber Companion | fix |
| File fingerprint capture turned off | fix |
| Plugin or extension below its floor; Surefire or Failsafe below 2.22.2 | fix |
| `rootProject.name` not set in a Gradle settings file | fix: set it to the name the Build Scans already show |
| Kotest below 5.6, Spek, FitNesse, other unsupported engines | report; leave the task out |
| CI test builds that do not publish Build Scans (`--no-scan`, `publishing.onlyIf`, `-Ddevelocity.scan.disabled`) | report: the Simulator gets no data from them |
| `ignoreFailures` (Gradle) or `testFailureIgnore` (Maven) | report: PTS learns from failures, and hidden ones make the Simulator's results meaningless |
| `--tests`, `-Dtest=` or `-Dit.test=` in CI commands | report: they make every matching test run |
| No test retry | report: a flaky class is always selected, which lowers the savings |
| A coverage gate (`jacocoTestCoverageVerification` or `koverVerify` in `check`, `jacoco:check` in `verify`, a Sonar quality gate on pull request builds) | note for enforce: PTS skips tests, so the coverage drops, locally too |

Fix what the table says to fix, as each reference describes, and nothing else: never change test
code, and report a framework change that takes more than adding an engine. After an engine change,
compare the test counts before and after; a different count means revert and report.

In enforce mode, every fix here must already be merged: if one is outstanding, stop and run simulate.

## 4. Ask the server

Run the dry run in the tool's reference on the in-scope tasks the inventory marked supported. It
uses the user's own credentials and publishes nothing. Read each task's lines with
`references/selection-reasons.md`:

| Status | When |
| --- | --- |
| **predicting** | the selection line names fewer selected classes than it has |
| **answered** | all classes selected, for none of the reasons below |
| **not enough history** | `fewer than fourteen days` reasons, or `fewer than fifty executions` for some of the task's classes: PTS runs those classes every time until each has run 50 times, failing or not |
| **never seen** | `Insufficient change history available for task/goal.`: CI does not publish scans for this task yet |
| **blocked** | not authorized, extension disabled, unreachable, or another reason in the second table |

None of these keeps a task out of scope; they say how much PTS will do for it at first.

When the dry run cannot run here (no Java, no network to the server, the build does not compile
locally), say so and go on with step 5 alone.

## 5. Read the Simulator

Fetch the Simulator's numbers for the project over the last 28 days with `scripts/pts-simulation.sh`,
and read each in-scope task with `scripts/pts-readiness.jq` (`references/simulator.md`). It prints,
per task, the simulated builds, the task failures PTS would have caught against the band for the
task's duration, the savings, the share of test time with too little history, and a one-line read:
whether PTS selects tests for it, has too little history yet, missed failures, or has little to gain.
An in-scope task with no row has no simulated builds in the window. The reference says what to do
when the endpoint cannot be reached.

## 6. Report

One table, one row per task or goal:

| Task | Kind | PTS | Server (step 4) | Simulator, 28 days (step 5) |
| --- | --- | --- | --- | --- |
| `:app:test` | unit | on | predicting | <builds> builds, <caught>/<failures> task failures caught (band <band>), <savings> saved, <insufficient> insufficient data: selects tests |
| `:app:e2eTest` | external: staging API | off | | |

PTS is **on**, **off** (external infrastructure, with what it talks to), or **blocked** (with the
reason and who has to act). Under the table:

- **Little or no PTS activity yet**: the tasks with not enough history or no simulated builds, and
  when they should start selecting (their classes reach 50 executions, about two weeks for a task CI
  runs daily). They still get PTS.
- **Missed failures**: the tasks whose caught failures are under the band, with the missed runs to
  look at in the Simulator (*Only incorrect*). A miss from infrastructure (a timeout, a dead agent)
  is not something PTS should predict.
- **Must-run classes** and **external tasks**, with the evidence, as the user confirmed them.
- the Simulator link for the project (`references/simulator.md`), for the user to look at themselves
- with any savings figure: the Simulator replays past builds, so live savings will differ
- what the server side needs that the skill cannot check: the Simulator or PTS entitlement; on a
  self-hosted server, enough memory for PTS (at least 4608 MiB of application heap, the background
  processor on busy instances)
- the reports from step 3
- the next step: run enforce

When step 3 changed nothing, simulate ends here. Otherwise it continues at step 9 with a pull
request for the fixes.

## 7. enforce: choose the builds

Rerun steps 1 to 5 first; the numbers may have moved since the last report. Enforce every task the
build controls, with its must-run classes, and leave out the external ones, as the user confirmed in
step 2; tasks with little history get PTS too. The Simulator's numbers never remove a task from
scope. On Gradle below 8.2, stop and
explain that a PTS-enabled test task is never cached nor up-to-date there; continue only if the user
accepts that.

Read every CI job that builds, and its triggers:

| Builds | PTS |
| --- | --- |
| local | on |
| local, with a coverage gate in `check` or `verify` | off for the gated tasks, unless the user moves the gate to a CI job that runs every test: otherwise a developer's own build fails once PTS skips tests |
| pull request jobs | on, through the switch below |
| pull request jobs with a coverage gate | off, unless the user moves or drops the gate: PTS skips tests, so the coverage drops |
| main or default branch, merge queue | off: they run the full suite, and they fill the build cache (test results from a run where PTS skipped tests are never stored) |
| nightly, scheduled | off |
| release, publish, deploy | off |
| release, publish, deploy run from a developer machine | off: ask whether any run outside CI; the Maven release plugin gets `-Dpts.enabled=false` in its `<arguments>`, otherwise the pull request says such builds pass `-Dpts.enabled=false` |

A job that runs on pull requests and on anything else (a push to the default branch, a merge queue,
a schedule) gets the switch for the pull request event only: on GitHub Actions
`${{ github.event_name == 'pull_request' && '-PptsOnCi' || '' }}` (Maven:
`-DptsEnabled=${{ github.event_name == 'pull_request' }}`), on GitLab only when
`$CI_PIPELINE_SOURCE == "merge_request_event"` and `$CI_MERGE_REQUEST_EVENT_TYPE != "merge_train"`.
Where the CI cannot tell the events apart, split the job.

The configuration keeps PTS off on the CI providers step 1 found, by their environment variables. A
build on any other CI counts as local and runs PTS, so the pull request names the providers covered.

Some job must still run every in-scope test without the switch: a default-branch, merge-queue or
scheduled one. When none does (CI runs only on pull requests), say so and propose one; the pull
request names the jobs that run every test.

Ask the user when a job's role is unclear, and show them this table for their jobs before changing
anything.

## 8. enforce: configure and wire CI

Add the configuration in the tool's reference (*enforce: the configuration*): PTS on for in-scope
tasks when the build is not CI, or when the switch is passed, with the must-run classes. Then add the switch to the pull request
jobs' build commands: `-PptsOnCi` for Gradle, `-DptsEnabled=true` for Maven. When a pipeline is not
defined in the repository, change nothing there and say in the pull request what has to change, and
where.

Keep it to that: STANDARD profile, must-run only for external infrastructure, no mode change. The pull request mentions the
options instead (*step 10*).

## 9. Check locally

Simulate, after fixes: the build still loads (`./gradlew help --no-scan`, `./mvnw -B -ntp validate`),
the test counts match, the inventory now marks the fixed tasks supported.

Enforce: the checks table in the tool's reference, every row.

If a check cannot run here, say so in the pull request instead of claiming it was checked.

**Never commit on the default or integration branch** (`main`, `master`, `develop`, or whatever the
repository merges into). If the checkout is on one, read the target's branch naming first (step 10)
and create a branch; if the user already checked out a feature branch, commit there. Commit only the
files this skill changed. Check `git status` before staging rather than after pushing.

## 10. Prepare and open the pull request

Read the target's own rules before writing anything: `.github/pull_request_template.md`,
`.github/PULL_REQUEST_TEMPLATE/`, `CONTRIBUTING.md` and `AI_POLICY.md`. Follow all of them: a linked
tracker, a branch named after the issue key, a commit trailer. Use the repository's own branch naming.
If there is no push access, fork and open the pull request from the fork (see *Rules*).

**The title is often linted.** Look for a workflow that reads `github.event.pull_request.title` and
take the rule from its configuration rather than from the template's examples.

**If the project has an AI policy, follow it.** State plainly what was used and what it did. Where
the policy asks for something that cannot be produced here, write that it was not done.

If the template or the contributing guide requires a linked issue or ticket, use the **tracking
reference**. If none was given, offer to file one: show the exact title and body, and offer to create
it as written, edit it first, or take an existing reference instead. Wait for the answer.

Simulate, the description:

```
Gets <tasks> ready for Develocity Predictive Test Selection. Nothing changes in which tests run.

- <each fix: engine added, plugin or extension bumped, fingerprints turned back on>
- Test counts before and after: <n> and <n>

Checked with <commands>: <results>.
```

Enforce, the description:

```
Turns on Develocity Predictive Test Selection for <tasks> in local builds and pull request builds.
<jobs that run every test, such as the default-branch and nightly builds> still run every test.

Which tests PTS may skip, as decided with <who> on <date>:
- On: <unit tasks>; <integration tasks the build controls: what they use>
- Off, external infrastructure: <task: what it talks to>
- Always run (must-run), external infrastructure inside a task that has PTS: <class: what it talks to>
- Not PTS tasks: <Android instrumented tests, other suites>
- Left out: <task: unsupported engine, not run on CI, ...>

Little or no PTS activity yet: <task: why, when it should start selecting>
Missed failures in the Simulator: <task: caught/failures, band>

- <files changed>
- Pull request jobs pass <-PptsOnCi | -DptsEnabled=true>: <jobs>
- PTS stays off on <CI providers>; a build on any other CI counts as local
- Simulator, last 28 days: <runs, task failures caught and savings, for the project and the largest tasks>
- -Dpts.enabled=false turns PTS off for any build

Checked with <commands>: <results>.

Before merging:
- The account behind CI's DEVELOCITY_ACCESS_KEY needs the "Use Predictive Test Selection" permission;
  without it, pull request builds log "Client not authorized" and run every test. Developers' own
  keys (or anonymous access) need it too, or local builds run every test.
```

Add to the enforce description, each in one line, only what applies: pull requests from forks get no
key and run every test, by design; coverage on the jobs that keep it; test results from a pull request
build where PTS skipped tests are not stored in the build cache; the follow-ups the user may want later
(`REMAINING_TESTS` mode on a nightly build, must-run classes with `includeClasses` or `@MustRun`, the
FAST profile after a few weeks). Add anything that was guessed, and nothing else.

**Then stop and confirm before anything leaves the machine.** Show the user the diff, the branch
name, the target, the title and the description, and wait. Push and open the pull request only on
their go-ahead. Apply any edits they ask for and show the result again.

## 11. Follow the checks

The pull request is not finished when it is opened. Wait for its checks and read any failure:

```
gh pr checks <n> --watch
gh run view <run id> --log-failed
```

On another forge, use its CLI or API. If the result cannot be read from here, say the checks were not
seen. Every failure falls into one of three buckets:

- **The change broke the build.** Fix it.
- **The change broke the build only because something is not there yet**: the key's permission, the
  entitlement. Still the change's fault: PTS must degrade to running every test, never to a failure.
- **The repository's own gate**, which the change cannot satisfy: a CLA or DCO, a required approval,
  a fork without secrets. Say which gate is red and what unblocks it, and tell the user.

**A fix-up is confirmed like the pull request was**: show its diff and the failure it answers, and
push only on the user's go-ahead. Add commits rather than force-pushing. Before calling a failure
unrelated or flaky, check the base branch's recent runs of the same job.

For enforce, read the pull request job's log: it shows `Predictive Test Selection: N of M test
classes selected`, or the reason PTS did not run (`references/selection-reasons.md`). Report that line
per task. No line is not proof that PTS ran: when the server selects every class, the line only shows
at `--info` (Gradle) or `-X` (Maven), and a switch that never reached the job prints nothing either.
Confirm from the job's Build Scan (the test task's Predictive Test Selection section) or from one run
at `--info` / `-X`. Then confirm that no job running on the default branch, a merge queue or a
schedule passes the switch.

## Rules

- **Never ask for, print, write or log an access key**, and never create one. Only the build tool
  and `scripts/pts-simulation.sh` touch the user's own key, and neither shows it. The user provisions
  a key themselves when the server asks for one.
- **Nothing is created in someone's tracker or CI without them seeing it first**: an issue, a fork, a
  pushed branch, a pull request. Show it, and wait.
- **PTS stays off on main-branch, nightly, release and deploy builds on the detected CI**, and never
  runs on a task that is not on JUnit Platform. Release or deploy builds run by hand pass
  `-Dpts.enabled=false`, and the pull request says so (step 7).
- **PTS never selects tests against external infrastructure**: such tasks stay off, and such
  classes are must-run. The user confirms the split, and the pull request records it.
- **Never change test code.** A framework change beyond adding an engine is reported, not done.
- **A PTS problem never fails a build.** Server errors already degrade to running every test; the
  configuration must keep PTS off where it cannot run.
