# Gradle

Manual: https://docs.develocity.ai/gradle/current/gradle-plugin/#test_retry

## Connected to Develocity

The `com.gradle.develocity` plugin is applied, with a `server` set, by the build itself: in `settings.gradle(.kts)`, the root `build.gradle(.kts)` on Gradle 5, or a convention plugin.
A build connected only through an init script (CI injection with `-I`, wherever the script lives) counts as not connected: the configuration below goes in build or settings files, where `develocity` does not resolve without that script. Skip it and say so.
`com.gradle.enterprise` instead is not supported.

## Minimum versions

Develocity Gradle plugin 3.17 for the `develocity.testRetry` DSL below, Gradle 5.0.
Tested frameworks: JUnit 4, JUnit 5, Spock 2, TestNG 7. Anything on the JUnit Platform should work.

## Existing retry mechanisms

A build with any of these is already configured: report it and change nothing (SKILL.md step 3).

- `develocity.testRetry { }` on test tasks, or `testRetry { }` in a Groovy build: report its `maxRetries` (and the condition around it, e.g. `isCI ? 1 : 0`) and `failOnPassedAfterRetry`.
- The `org.gradle.test-retry` plugin and its `retry { }` blocks. It retries local builds too, and conflicts with the Develocity retry, which `systemProp.develocity.testretry.enabled=false` in `gradle.properties` usually turns off.

`systemProp.develocity.testretry.enabled=false` on its own is not a configured retry: the project turned the Develocity retry off on purpose. Skip the build, change nothing, and report it under "Not changed" as "Develocity test retry turned off on purpose in `gradle.properties`", not as "test retry already configured".

A JUnit `@RetryingTest`, `@Rerun` or a custom extension on specific tests is not a build-wide retry: leave them alone and mention them in the pull request.

## Configuration

Configure every `Test` task with `tasks.withType<Test>().configureEach`, once, in the first of these that applies:

1. a convention plugin (in `build-logic`, `buildSrc` or another included build) applied by the projects with tests: the one that already configures their `Test` tasks, else the shared one they all apply. When they apply different convention plugins with no shared one, each of those that projects with tests apply. This follows the project's own pattern, and works with project isolation.
2. without a convention plugin, the settings file's `gradle.allprojects { tasks.withType<Test>().configureEach { } }` block, when it has one (Predictive Test Selection's configuration goes there): add the retry to that `configureEach` body, written as in the settings-file snippet below, rather than opening a second place.
3. else, without project isolation, the root build file, in `allprojects { }` (`subprojects { }` when the root project has no tests). Create it when there is none. A single block there reaches every project, whatever plugins they apply.
4. without a convention plugin and with project isolation on (`org.gradle.unsafe.isolated-projects=true`), where `allprojects` is not allowed: `gradle.lifecycle.beforeProject { }` in the settings file, next to the `develocity` block (Gradle 8.8+).

In that place, add to an existing `tasks.withType<Test>().configureEach` or `allprojects`/`subprojects` block when there is one, rather than opening a new one.

Leave the projects' own `Test` configuration alone.

Read the environment through `providers`, so the configuration cache keeps working. Gradle below 6.1 has no `providers.environmentVariable`: use `System.getenv("<CI_VAR>") != null`.

Kotlin, in the root build file:

```kotlin
allprojects {
    tasks.withType<Test>().configureEach {
        develocity.testRetry {
            maxRetries.set(providers.environmentVariable("<CI_VAR>").map { 2 }.orElse(0))
        }
    }
}
```

Kotlin, in a project build file:

```kotlin
tasks.withType<Test>().configureEach {
    develocity.testRetry {
        maxRetries.set(providers.environmentVariable("<CI_VAR>").map { 2 }.orElse(0))
    }
}
```

Kotlin, in the settings file, with project isolation (in an existing `gradle.allprojects` block, the same `tasks.withType<Test>().configureEach` body):

```kotlin
gradle.lifecycle.beforeProject {
    tasks.withType<Test>().configureEach {
        extensions.getByType<com.gradle.develocity.agent.gradle.test.DevelocityTestConfiguration>().testRetry {
            maxRetries.set(providers.environmentVariable("<CI_VAR>").map { 2 }.orElse(0))
        }
    }
}
```

Kotlin, in a precompiled convention plugin: the same as in a project build file. In a convention plugin written as a Java or Kotlin class, use `test.getExtensions().getByType(DevelocityTestConfiguration.class).getTestRetry()` instead. The `develocity` accessor of `Test` ships in the Develocity plugin jar, so the convention plugin build needs it to compile against, in its build file (e.g. `build-logic/build.gradle.kts`), with the version the settings file applies, unless it already has it:

```kotlin
dependencies {
    compileOnly("com.gradle:develocity-gradle-plugin:<version>")
}
```

Groovy, in the root build file (in a convention plugin or a project build file, without `allprojects`; Groovy resolves `develocity` at run time, so no dependency is needed):

```groovy
allprojects {
    tasks.withType(Test).configureEach {
        develocity.testRetry {
            maxRetries = providers.environmentVariable('<CI_VAR>').map { 2 }.orElse(0)
        }
    }
}
```

With several CI variables: `providers.environmentVariable("A").orElse(providers.environmentVariable("B")).map { 2 }.orElse(0)`.
Add `failOnPassedAfterRetry.set(true)` (`failOnPassedAfterRetry = true`) only when fail on flaky tests is asked for: `false` is the default.

## Temporary flaky test

Retries run in a new test JVM, so the state goes in a marker file. The test cleans up after itself: the marker is only created on CI, and the retry deletes it, so no run leaves it behind. For an `integrationTest` suite, put it in `src/integrationTest/java` and run `:<module>:integrationTest`. JUnit 5:

```java
package <package of the existing tests>;

import static org.junit.jupiter.api.Assertions.fail;

import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import org.junit.jupiter.api.Test;

class TemporaryFlakyTest {

    @Test
    void failsOnFirstAttempt() throws Exception {
        Path marker = Paths.get("build", "temporary-flaky-test.marker");
        if (Files.deleteIfExists(marker)) {
            return; // the retry: passes, and leaves nothing behind
        }
        if (System.getenv("<CI_VAR>") != null) {
            Files.createDirectories(marker.getParent());
            Files.createFile(marker);
        }
        fail("Fails on the first attempt only");
    }
}
```

The test runs in the project directory, so the marker lands in its `build` directory. Keep the class name `TemporaryFlakyTest`, so the filters below match. JUnit 4: `org.junit.Test`, `org.junit.Assert.fail`, a public class and method. TestNG: `org.testng.annotations.Test`, `org.testng.Assert.fail`, public. Spock:

```groovy
class TemporaryFlakyTest extends spock.lang.Specification {
    def "fails on first attempt"() {
        given:
        def marker = java.nio.file.Paths.get("build", "temporary-flaky-test.marker")
        def retry = java.nio.file.Files.deleteIfExists(marker)
        if (!retry && System.getenv("<CI_VAR>") != null) {
            java.nio.file.Files.createDirectories(marker.parent)
            java.nio.file.Files.createFile(marker)
        }

        expect:
        retry
    }
}
```

## Verify

```
<CI_VAR>=true ./gradlew :<module>:test --tests '*TemporaryFlakyTest' --rerun --no-build-cache
```

Expect a `TemporaryFlakyTest > ... FAILED` line (its form depends on the framework), `2 tests completed, 1 failed` and `BUILD SUCCESSFUL`: the passing attempt is not printed. With fail on flaky tests, `BUILD FAILED` with `There were failing tests.`, like the local run: only `2 tests completed` against `1 test completed` tells them apart, and the test report.

The test report shows the retry: `<module>/build/test-results/<task>/TEST-<package>.TemporaryFlakyTest.xml` has `tests="2" failures="1"` and the test case twice, first with a `<failure>`, then without.

```
env -u <CI_VAR> ./gradlew :<module>:test --tests '*TemporaryFlakyTest' --rerun
```

Expect `1 test completed, 1 failed` and `BUILD FAILED`: no retry. `--rerun` needs Gradle 7.6; below, use `--rerun-tasks`. When the build sets `<CI_VAR>` itself in the shell (e.g. `GITHUB_ACTIONS` on a GitHub runner), unset all of them.
