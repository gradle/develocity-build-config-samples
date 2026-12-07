# Maven

Manual: https://docs.develocity.ai/maven/current/maven-extension/#test_retry

The retry is Surefire's and Failsafe's `rerunFailingTestsCount`: a failing test is rerun right after it fails, in the same JVM. The Develocity extension reports a test that fails, then passes, as FLAKY.

## Connected to Develocity

`.mvn/extensions.xml` declares `com.gradle:develocity-maven-extension` and `.mvn/develocity.xml` sets a server URL.
`com.gradle:gradle-enterprise-maven-extension` instead is not supported.

## Minimum versions

- JUnit 4: any Surefire or Failsafe version
- JUnit 5: Surefire and Failsafe 3.0.0-M4
- Fail on flaky tests (`failOnFlakeCount`): Surefire and Failsafe 3.0.0-M6
- TestNG: not supported by `rerunFailingTestsCount`. Skip the module and say so.

The version used is the one in the effective POM, which comes from Maven's super POM when the project does not set it:

```
./mvnw -B -q help:effective-pom -Doutput=/dev/stdout | grep -A1 -E 'maven-(surefire|failsafe)-plugin</artifactId>' | grep -v -- '^--$' | tr -d ' ' | paste - - | sort -u
```

Below the minimum, say which version to upgrade to, and upgrade it in the parent POM's `pluginManagement` once the user agrees.

## Existing retry mechanisms

A build tool with any of these is already configured: report it and change nothing (SKILL.md step 3).

- `rerunFailingTestsCount` in a Surefire or Failsafe plugin `configuration`.
- `surefire.rerunFailingTestsCount` or `failsafe.rerunFailingTestsCount` in `<properties>` or in a profile: report the profile's activation as the CI condition, or that local builds retry too.
- `-Dsurefire.rerunFailingTestsCount=...` or `-Dfailsafe.rerunFailingTestsCount=...` in the CI pipeline.
- `failOnFlakeCount` reports whether flaky tests fail the build.

A JUnit `@RetryingTest` or a custom extension on specific tests is not a build-wide retry: leave them alone and mention them in the pull request.

## Configuration

In the parent POM every module inherits from (the root `pom.xml` in most builds), add a profile activated by the CI variable:

```xml
<profiles>
  <profile>
    <id>ci-test-retry</id>
    <activation>
      <property>
        <name>env.<CI_VAR></name>
      </property>
    </activation>
    <properties>
      <surefire.rerunFailingTestsCount>2</surefire.rerunFailingTestsCount>
      <failsafe.rerunFailingTestsCount>2</failsafe.rerunFailingTestsCount>
    </properties>
  </profile>
</profiles>
```

When fail on flaky tests is asked for, add to the same `<properties>`:

```xml
      <surefire.failOnFlakeCount>1</surefire.failOnFlakeCount>
      <failsafe.failOnFlakeCount>1</failsafe.failOnFlakeCount>
```

Add the profile to an existing `<profiles>` block when there is one. A profile activates on a single property, so with several CI variables add one profile per variable, `ci-test-retry-<provider>`, with the same properties.
Leave out the Failsafe properties when no module uses Failsafe.

Activating a profile turns off every `activeByDefault` profile of the same POM: Maven keeps those only while no other profile of that POM is active. Check the POM that would get the profile for `<activeByDefault>true</activeByDefault>`. When there is one, add no profile: pass the properties on the Maven command of the CI pipeline instead, e.g. `./mvnw -B verify -Dsurefire.rerunFailingTestsCount=2 -Dfailsafe.rerunFailingTestsCount=2` (plus `-Dsurefire.failOnFlakeCount=1 -Dfailsafe.failOnFlakeCount=1` for fail on flaky tests). CI is then the pipeline itself, not `<CI_VAR>`: say so in the pull request. Verify the CI way with the same properties instead of `<CI_VAR>=true`. Never change the activation of the existing profile.

When the root `pom.xml` is only an aggregator, use the top-most parent the modules share instead. Only modules no shared parent reaches get the profile in their own POM. Never repeat it in modules that inherit it.

## Temporary flaky test

JUnit 5, in `src/test/java` of a module:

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
        Path marker = Paths.get("target", "temporary-flaky-test.marker");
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

Surefire runs the tests in the module directory, so the marker lands in its `target` directory. It is only created on CI, and the retry deletes it, so no run leaves it behind. Adapt to JUnit 4 (`org.junit.Test`, `org.junit.Assert.fail`, public class) when that is what the module uses.

## Verify

With the profile, check that the CI way only adds it to the active ones:

```
<CI_VAR>=true ./mvnw -B -q help:active-profiles -Doutput=/dev/stdout
env -u <CI_VAR> ./mvnw -B -q help:active-profiles -Doutput=/dev/stdout
```

The two lists, per module, differ by `ci-test-retry` only. Profiles from the user's `settings.xml` (`source: external`) show up in both, which is expected.

```
<CI_VAR>=true ./mvnw -B -pl <module> -am test -Dtest=TemporaryFlakyTest -Dsurefire.failIfNoSpecifiedTests=false -Ddevelocity.cache.remote.storeEnabled=false
```

Expect `Flakes: 1` in the Surefire summary and `BUILD SUCCESS`. With fail on flaky tests, `BUILD FAILURE` with `There is 1 flake and failOnFlakeCount is set to 1.` The Build Scan shows the test as FLAKY.

The test report shows the retry: `<module>/target/surefire-reports/TEST-<package>.TemporaryFlakyTest.xml` (`failsafe-reports` for Failsafe) has a `<flakyFailure>` in the test case.

```
env -u <CI_VAR> ./mvnw -B -pl <module> -am test -Dtest=TemporaryFlakyTest -Dsurefire.failIfNoSpecifiedTests=false
```

Expect `BUILD FAILURE` with `There are test failures.`, the failure listed once with no `Run 2:` line, and no `<rerunFailure>` in the report: no retry. A retried test that keeps failing shows `Run 1:`, `Run 2:`, ... and a `<rerunFailure>` per retry. Without `mvnw`, use `mvn`.

Failsafe: name the test `TemporaryFlakyIT`, in `src/test/java` of a module using Failsafe, and run:

```
<CI_VAR>=true ./mvnw -B -pl <module> -am verify -Dtest=NONE -Dsurefire.failIfNoSpecifiedTests=false -Dit.test=TemporaryFlakyIT -Dfailsafe.failIfNoSpecifiedTests=false -Ddevelocity.cache.remote.storeEnabled=false
env -u <CI_VAR> ./mvnw -B -pl <module> -am verify -Dtest=NONE -Dsurefire.failIfNoSpecifiedTests=false -Dit.test=TemporaryFlakyIT -Dfailsafe.failIfNoSpecifiedTests=false
```

Expect the same as with Surefire: `Flakes: 1` and `BUILD SUCCESS`, then `BUILD FAILURE` with `There are test failures.` and no `Run 2:` line. The report is in `failsafe-reports`.
