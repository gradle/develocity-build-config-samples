# Gradle

## Versions

Read Gradle from `gradle/wrapper/gradle-wrapper.properties` (`gradle --version` without a wrapper), and
the Develocity plugin from the settings file (the root `build.gradle(.kts)` on Gradle 5). Never upgrade
Gradle as part of this skill.

| Component | Floor | Below it |
| --- | --- | --- |
| Gradle | 5.4 | PTS does not support the build: report and stop |
| Gradle | 6.6 | no `--no-configuration-cache`: leave it out of the inventory command |
| Gradle | 6.8 | a settings script has no `providers` (a build script has `providers.gradleProperty` from 6.2): the enforce configuration reads the switch with `gradle.startParameter.projectProperties["ptsOnCi"]`, with the same value check |
| Gradle | 7.6 | no per-task `--rerun`: use `--rerun-tasks` wherever this reference says `--rerun` |
| Gradle | 8.2 | a PTS-enabled `Test` task is never cached nor up-to-date: `enforce` stops and asks (SKILL.md step 7) |
| Gradle | 8.3 | no `--test-dry-run`: the server check and the enforce checks run the selected tests for real; say so and ask before running them |
| Develocity plugin | 3.17.4 | the plugin ignores the JVM's proxy settings for PTS requests |

Bump the plugin to the latest release when it is below a floor:

```
curl -s https://plugins.gradle.org/m2/com/gradle/develocity/com.gradle.develocity.gradle.plugin/maven-metadata.xml
```

Take `<release>`, never `<latest>`.

## Inventory

```
./gradlew help -q --no-scan --no-configuration-cache -I <skill dir>/scripts/pts-readiness.init.gradle | grep '^PTS-READINESS'
```

One line for the build and one per `Test` task. It resolves each task's test runtime classpath, so the
first run downloads dependencies. `supported=no` comes with the reason; `ptsEnabled=true` means PTS is
already configured for that task (SKILL.md step 1). `fileFingerprints=default` means on. `testLibs`
names what on the classpath tells the kind of test (SKILL.md step 2): `testcontainers`, `wiremock`,
`mockwebserver`, `h2`, `hsqldb` and `robolectric` point to tests the build controls; `rest-assured`,
`selenium`, `playwright`, `jdbc-driver` without `testcontainers`, or `cloud-sdk` point to a test that
may talk to external infrastructure. Read the task's configuration and the tests to be sure.

## Fixing blockers

Change the build file that configures the task, and nothing else.

**JUnit 4 on `useJUnit()`.** Add the vintage engine and switch the task to JUnit Platform:

```kotlin
dependencies {
    testRuntimeOnly("org.junit.vintage:junit-vintage-engine:<version>")
    testRuntimeOnly("org.junit.platform:junit-platform-launcher")   // needed explicitly on Gradle 9
}
tasks.test { useJUnitPlatform() }
```

On Android, `test` is a lifecycle task, not a `Test`: the unit test tasks are
`test<Variant>UnitTest`. Use `tasks.withType(Test).configureEach { useJUnitPlatform() }` (or
`android { testOptions { unitTests.all { useJUnitPlatform() } } }`) in the module, or in the script
every module applies, and the vintage engine as `testRuntimeOnly` there.

Take the version from the JUnit BOM or version catalog the build already uses; otherwise the latest
5.x release of `org.junit.vintage:junit-vintage-engine`. Report instead of changing when the task
uses `useJUnit { includeCategories / excludeCategories }`: on JUnit Platform those become tags, and
translating them is the team's call.

**TestNG on `useTestNG()`.** Same move with `org.junit.support:testng-engine` (it needs TestNG on the
classpath, which the build already has). Report instead of changing when `useTestNG { }` sets
suites, groups or listeners.

**Cucumber.** Apply `com.gradle.cucumber.companion` in each project that runs Cucumber through JUnit
Platform, at the latest release:

```
curl -s https://plugins.gradle.org/m2/com/gradle/cucumber/companion/com.gradle.cucumber.companion.gradle.plugin/maven-metadata.xml
```

**File fingerprints.** Remove `fileFingerprints = false` from the `develocity { buildScan { capture { } } }`
block, `-Dscan.capture-file-fingerprints=false` from CI commands and `GRADLE_OPTS`, and
`systemProp.scan.capture-file-fingerprints=false` from `gradle.properties`.

**After any engine change, compare test counts.** Adding Jupiter where vintage was needed discovers
zero tests and passes. Run the affected tasks before and after the change, with PTS off:

```
./gradlew <task path> --rerun [<task path> --rerun ...] --no-scan -Dpts.enabled=false
find . -path '*/build/test-results/*' -name '*.xml' -exec grep -o '<testcase ' {} + | wc -l
```

A different count is a broken change: revert it and report.

## Server check (dry run)

```
./gradlew <task path> --rerun --test-dry-run [<task path> --rerun --test-dry-run ...] --no-scan -Dpts.enabled=true --info
```

- `--rerun` and `--test-dry-run` after every task path: both are options of the task before them.
  An up-to-date task asks the server nothing, and a task without `--test-dry-run` runs its tests.
- `--test-dry-run` needs Gradle 8.3; below it, leave it out, and ask first: the selected tests run.
- `--no-scan` keeps the run out of the history the Simulator and the model learn from.
- `-Dpts.enabled=true` turns PTS on for every `Test` task, so list only tasks the inventory marked
  `supported=yes`: on a task that is not on JUnit Platform the build fails, even with
  `fallbackToRegularExecutionOnMissingPrerequisites` (plugin 4.6.1).

Read the result with `references/selection-reasons.md`:

```
grep -E 'Predictive Test Selection|fewer than fourteen days|fewer than fifty executions'
```

## enforce: the configuration

Put it in the settings file, after the `develocity {}` block. When the build already configures `Test`
tasks in one place, a convention plugin or a root build script's `subprojects {}` or `allprojects {}`
block (next to `testRetry`, for example), put it there instead, as the same
`tasks.withType<Test>().configureEach { }` body with `ptsOnCi` and `isCI` defined next to it.

Kotlin DSL:

```kotlin
val ptsOnCi = providers.gradleProperty("ptsOnCi").map { it.isEmpty() || it.toBoolean() }.getOrElse(false)
gradle.allprojects {
    tasks.withType<Test>().configureEach {
        val inScope = name == "test"
        extensions.getByType<com.gradle.develocity.agent.gradle.test.DevelocityTestConfiguration>().predictiveTestSelection {
            enabled.set(provider { inScope && options is JUnitPlatformOptions && (!isCI || ptsOnCi) })
            mustRun { includeClasses.addAll("com.acme.payments.LivePaymentGatewayTest") }
        }
    }
}
```

Groovy DSL:

```groovy
def ptsOnCi = providers.gradleProperty('ptsOnCi').map { it.isEmpty() || it.toBoolean() }.getOrElse(false)
gradle.allprojects {
    tasks.withType(Test).configureEach { task ->
        def inScope = task.name == 'test'
        task.develocity.predictiveTestSelection {
            enabled = provider { inScope && task.options instanceof JUnitPlatformOptions && (!isCI || ptsOnCi) }
            mustRun { includeClasses.addAll('com.acme.payments.LivePaymentGatewayTest') }
        }
    }
}
```

- `inScope` holds the scope the user confirmed: the tasks the build controls, with the tasks against
  external infrastructure as the exclusions. By name when the in-scope tasks share one
  (`name == "test"`, `name in setOf("test", "unitTest")`; on Android the variant CI runs, such as
  `name == "testDebugUnitTest"`, one variant per module), by path when they do not
  (`path in setOf(":app:test", ":core:test")`), with the exclusions spelled out
  (`&& path != ":app:e2eTest"`). Exclude by path, too, any task the inventory marked `supported=no`
  that matches the name (an unsupported engine, Cucumber without the Companion).
- `mustRun` holds the classes against external infrastructure inside an in-scope task, fully
  qualified (`*` patterns work, `com.acme.*.Live*Test`); PTS always runs them. Leave it out when step
  2 found none.
- The `options is JUnitPlatformOptions` check is lazy, so it sees what the project's build script set
  later. It keeps PTS off a task that is not on JUnit Platform, which would otherwise fail the build.
- `gradle.allprojects`, not `gradle.lifecycle.beforeProject`: an isolated `beforeProject` action
  cannot reference the settings script's variables, and fails the build. `gradle.allprojects` is
  cross-project configuration, so a build with Isolated Projects on
  (`org.gradle.unsafe.isolated-projects=true`) gets the convention-plugin placement instead.
- `isCI` is the CI check the settings file already has (onboarding adds it), testing for the
  variables of the CI providers the repository uses. When there is none, define it from the providers
  SKILL.md step 1 found, testing for presence, as onboarding does:
  `val isCI = listOf("GITHUB_ACTIONS").any { System.getenv(it) != null }` (`shared/references/ci-providers.md` lists
  the variables). A build on a CI it does not name counts as local
  and runs PTS: the pull request names the providers it covers.
- `ptsOnCi` reads the value: `-PptsOnCi` and `-PptsOnCi=true` turn PTS on, `-PptsOnCi=false` does not,
  so a CI template can pass a condition.
- Gradle 5: the same body in the root `build.gradle(.kts)`, as `allprojects { }`, after the
  `develocity {}` block. Below the floors in *Versions*, read the switch from `gradle.startParameter`.

CI pull request jobs add `-PptsOnCi` to their Gradle command.

## enforce: checks

All with `--rerun --test-dry-run --no-scan --info` on one in-scope task (plain `--rerun` below
Gradle 8.3). `--info` matters: when the server selects every class, the line only shows at info level.

| Run | Expect |
| --- | --- |
| no extra flags | a `Predictive Test Selection` line |
| `<CI_VAR>=true`, for each provider that builds the repository | no `Predictive Test Selection` line |
| `<CI_VAR>=true` and `-PptsOnCi` | a `Predictive Test Selection` line |
| `<CI_VAR>=true` and `-PptsOnCi=false` | no `Predictive Test Selection` line |
| an excluded task, with `-PptsOnCi` | no line for that task |
| `-Dpts.enabled=false` | no line (the kill switch) |
| with a coverage gate in `check`: `check` on one in-scope project, without `--test-dry-run` | passes |

Then once with `--configuration-cache` when the build uses it, and on Gradle 8.2 or later run the
in-scope task twice without `--rerun`: the second run is `UP-TO-DATE` or `FROM-CACHE`.
