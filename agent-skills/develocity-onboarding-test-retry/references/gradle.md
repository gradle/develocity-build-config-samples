# Gradle

Manual: https://docs.develocity.ai/gradle/current/gradle-plugin/#test_retry

## Connected to Develocity

The `com.gradle.develocity` plugin is applied, with a `server` set: in `settings.gradle(.kts)`, the root `build.gradle(.kts)` on Gradle 5, a convention plugin, or an init script.
`com.gradle.enterprise` instead is not supported.

## Minimum versions

Develocity Gradle plugin 3.17 for the `develocity.testRetry` DSL below, Gradle 5.0.
Tested frameworks: JUnit 4, JUnit 5, Spock 2, TestNG 7. Anything on the JUnit Platform should work.

## Existing retry mechanisms

- The `org.gradle.test-retry` plugin and its `retry { }` blocks: remove the plugin (from `plugins { }`, the version catalog, `build-logic` dependencies) and rename `retry { }` to `develocity.testRetry { }`, which has the same API. Kotlin DSL imports of `org.gradle.testretry.*` go too. Keep its `filter`, `classRetry` and `maxFailures` settings, and drop its `maxRetries` and `failOnPassedAfterRetry`: the shared configuration below sets them from the inputs, CI only. In a build script:

  ```kotlin
  tasks.test {
      develocity.testRetry {
          maxFailures.set(10)
      }
  }
  ```
- `systemProp.develocity.testretry.enabled=false` in `gradle.properties` turns the Develocity retry off: remove it once the plugin above is gone.
- A JUnit `@RetryingTest`, `@Rerun` or a custom extension on specific tests: leave them alone and mention them in the pull request.

## Configuration

Configure every `Test` task with `tasks.withType<Test>().configureEach`, where the project already configures its test tasks:

1. the convention plugin that configures them (`build-logic`, `buildSrc`), if there is one. Projects that do not apply it get the same block in their own build file.
2. else the root build file, in `allprojects { }` (or `subprojects { }` when the root project has no tests)

Read the environment through `providers`, so the configuration cache keeps working. Gradle below 6.1 has no `providers.environmentVariable`: use `System.getenv("<CI_VAR>") != null`.

Kotlin, in a build file:

```kotlin
tasks.withType<Test>().configureEach {
    develocity.testRetry {
        maxRetries.set(providers.environmentVariable("<CI_VAR>").map { 2 }.orElse(0))
        failOnPassedAfterRetry.set(false)
    }
}
```

Kotlin, in a precompiled convention plugin, where the `develocity` accessor of `Test` is not generated:

```kotlin
import com.gradle.develocity.agent.gradle.test.DevelocityTestConfiguration

tasks.withType<Test>().configureEach {
    extensions.getByType<DevelocityTestConfiguration>().testRetry {
        maxRetries.set(providers.environmentVariable("<CI_VAR>").map { 2 }.orElse(0))
        failOnPassedAfterRetry.set(false)
    }
}
```

The convention plugin build then needs the plugin to compile against, in `build-logic/build.gradle.kts`, with the version the settings file applies:

```kotlin
dependencies {
    compileOnly("com.gradle:develocity-gradle-plugin:<version>")
}
```

Groovy:

```groovy
tasks.withType(Test).configureEach {
    develocity.testRetry {
        maxRetries = providers.environmentVariable('<CI_VAR>').map { 2 }.orElse(0)
        failOnPassedAfterRetry = false
    }
}
```

With several CI variables: `providers.environmentVariable("A").orElse(providers.environmentVariable("B")).map { 2 }.orElse(0)`.
`failOnPassedAfterRetry` is `true` when fail on flaky tests is asked for.

## Temporary flaky test

Retries run in a new test JVM, so the state goes in a marker file. JUnit 5:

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
        if (Files.notExists(marker)) {
            Files.createDirectories(marker.getParent());
            Files.createFile(marker);
            fail("Fails on the first attempt only");
        }
    }
}
```

The test runs in the project directory, so the marker lands in its `build` directory. Adapt to JUnit 4 (`org.junit.Test`, `org.junit.Assert.fail`, public class), Spock or TestNG when that is what the module uses.

## Verify

```
rm -f <module>/build/temporary-flaky-test.marker
<CI_VAR>=true ./gradlew :<module>:test --tests '*TemporaryFlakyTest' --rerun
```

Expect `TemporaryFlakyTest > failsOnFirstAttempt() FAILED`, `2 tests completed, 1 failed` and `BUILD SUCCESSFUL` (or `BUILD FAILED` with fail on flaky tests): the passing attempt is not printed. The Build Scan shows the test as FLAKY.

```
rm -f <module>/build/temporary-flaky-test.marker
env -u <CI_VAR> ./gradlew :<module>:test --tests '*TemporaryFlakyTest' --rerun
```

Expect `1 test completed, 1 failed` and `BUILD FAILED`: no retry. `--rerun` needs Gradle 7.6; below, use `--rerun-tasks`. When the build sets `<CI_VAR>` itself in the shell (e.g. `GITHUB_ACTIONS` on a GitHub runner), unset all of them.
