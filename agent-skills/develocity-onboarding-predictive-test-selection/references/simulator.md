# Reading the Simulator

The Simulator runs on the server, over every published Build Scan with test results and file
fingerprints, once the license enables the Simulator or PTS. It answers, per test task or goal: how
often would PTS have caught a failing run, and how much test time would it have saved.

## Fetch the numbers

```
bash <skill dir>/scripts/pts-simulation.sh <server url> <project> > <scratch>/simulation.json
jq -r -f <skill dir>/scripts/pts-readiness.jq <scratch>/simulation.json
```

- `<project>` is the Build Scan project name. Gradle: the root project name. Maven: the
  `groupId:artifactId` of the module that runs the goal, not of the top-level POM; for a multi-module
  build pass `""` and keep the rows of the repository's modules. An empty `""` lists every project the
  key may see, which also helps when the name is unclear.
- Optional third to sixth arguments: the window in days (28), the profile (`standard`; also
  `conservative`, `fast`), a Build Scan tag to narrow to the builds PTS would run on (`""` for none),
  and the window's end as `YYYY-MM-DDTHH:MM:SSZ` (now), to look back at an earlier period.
- Targets are named as in Build Scans: `:app:test` for Gradle, `surefire:test@default-test` or
  `failsafe:integration-test@default` for Maven.
- Without jq, read the JSON and apply the criteria below by hand.

The script calls `<server>/predictive-test-selection/info/simulation-performance`, the endpoint behind
the Simulator page. It is not part of the documented API and may change: if the response does not
have `"type": "simulation-performance"` and a `content` list, fall back below.

**Authentication.** The script calls the server through `shared/scripts/develocity-api.sh`, with the
user's own key, checked in SKILL.md step 1. The key needs **View Build Scans** on current servers
(older ones, before about 2025.1, ask for **Use Predictive Test Selection**), and results cover only
projects the user may see.

| Status | Means | Next |
| --- | --- | --- |
| 200, empty `content` | the project has no simulated builds in the window: wrong name, no scans with tests, or the Simulator is new | check the name with `""`; otherwise no PTS activity yet |
| 401 | the key was rejected since step 1 | stop: the user provisions a new key (`shared/references/access-key.md`) and reruns |
| 403 | the key's user lacks the permission above | tell the user which permission a Develocity administrator grants, and fall back |
| 404, 503 | neither the Simulator nor PTS is enabled on the license, or the server has no such endpoint | the Develocity administrator or Solutions Engineer enables the Simulator; else fall back |

## What the numbers say

The numbers do not decide which tasks get PTS: every task whose tests the build controls does
(SKILL.md step 2). They say how much PTS will do for each, and where to look. `pts-readiness.jq`
prints the first line that applies:

| Line | When | Means |
| --- | --- | --- |
| none yet: no simulated builds, no test time recorded | no simulated run of the task in the window, or none with test time | PTS runs every test of the task until CI has published scans for it for 14 days and its classes have run 50 times |
| fix first: runs without file fingerprints | `targetExecutionsWithInputCaptureIssues` above 0 | those runs cannot be predicted: turn fingerprint capture back on (SKILL.md step 3) |
| little yet | more than 10% of the task's test time in classes with too little history | PTS runs every class with fewer than 50 executions, failing or not, and every test of a task the server has seen for under 14 days; it selects more as they build up history, about two weeks for a task CI runs daily |
| ...; missed failures (added to any line above or below) | task failures caught under the band for its mean duration: under 1 min 99%, 1 to 5 min 98%, 5 to 10 min 95%, over 10 min 90% | a missed failure is a failing change that would have merged green: look at the missed runs |
| selects tests; little to gain | savings under 10% | PTS will skip little |
| selects tests | none of the above | |

For missed failures, open the Simulator, switch on *Only incorrect*, and look at the missed runs.
Failures from infrastructure (a timeout, a dead agent, an out-of-memory) are not something PTS should
predict. If 98 of 100 failures were caught and one miss was infrastructure, the rate is 98 of 99. A
miss on a test against external infrastructure means it should be a must-run class.

The dry run (SKILL.md step 4) names the classes under 50 executions; the Simulator shows only their
share of test time. The bands are this skill's own review thresholds, not a gate. The 14 days and 50
executions are the server's own limits.

Tell the user, with the savings, that the Simulator replays past builds: live savings depend on the
changes still to come, and will differ.

## The Simulator page

Always give the user the page, so they can check the numbers themselves:

```
<server>/scans/test-selection?predictive-test-selection.view=simulator&search.rootProjectNames=<project>&search.relativeStartTime=P28D
```

Add `&predictive-test-selection.testTarget=<project>%20%E2%80%BA%20<task path>` to open one Gradle task
(`›` between the project and the task path). URL-encode the project name.

## Fallback: the public API

When the endpoint above is unavailable, the documented Builds API carries the same simulation per
build, for a key with **Access build data via the API**, which step 1 checked. Call it as
`shared/references/develocity-api.md` says:

```
bash <shared folder>/scripts/develocity-api.sh <server> /api/builds --data-urlencode query=project:<project> \
  --data-urlencode fromInstant=<epoch ms> --data-urlencode models=gradle-test-performance
```

(`maven-test-performance` for Maven; page with `fromBuild=<last id>` until a page is empty.) For each
build, `models.gradleTestPerformance.model.testTasks[]` (or `mavenTestPerformance...testGoals[]`) has
the task's `serialExecutionTime`, `tests.failedTestClassesCount`, and
`testAcceleration.predictiveTestSelection.simulation.standard`. Sum over the window:

- savings: Σ `serialTimeSavingsPotential` / Σ `serialExecutionTime`
- insufficient data, by class count (an approximation: the criteria weigh by test time): Σ `testClassesCountSelectedDueToInsufficientData` /
  Σ (`avoidableTestClassesCount` + `unavoidableTestClassesCount` + `testClassesCountSelectedDueToInsufficientData`)
- task failures caught: of the runs with `failedTestClassesCount` > 0, the share where
  `failedTestClassesPredictedCount` is lower than `failedTestClassesCount` (PTS would have run at
  least one failing class)

`failedTestClassesPredictedCount` counts the failed classes PTS would have **missed**, despite its name.
Doing this by hand takes many requests; when even this is not available, give the user the Simulator
page and the criteria table, and ask them to read the numbers off it.
