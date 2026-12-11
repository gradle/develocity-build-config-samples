# Maven

Manual: https://docs.develocity.ai/maven/current/maven-extension/#test_retry

The retry is Surefire's and Failsafe's `rerunFailingTestsCount`: a failing test is rerun right after it fails, in the same JVM. The Develocity extension reports a test that fails, then passes, as FLAKY.

## Connected to Develocity

`.mvn/extensions.xml` declares `com.gradle:develocity-maven-extension` and `.mvn/develocity.xml` sets a server URL.
`com.gradle:gradle-enterprise-maven-extension` instead is not supported.

## Minimum versions

- JUnit 4: Surefire and Failsafe 2.18, the first with `rerunFailingTestsCount`. Maven 3.8 and older bind Surefire 2.12.4 when the project does not pin a version: that build gets no retry, so it is below the minimum.
- JUnit 5: Surefire and Failsafe 3.0.0-M4
- Fail on flaky tests (`failOnFlakeCount`): Surefire and Failsafe 3.0.0-M6
- TestNG: supported by `rerunFailingTestsCount` from Surefire and Failsafe 3.6.0, which run every framework through the JUnit Platform. Below 3.6.0, skip the module and say so: the parent POM's properties still reach it, so check its plugin version, not only its tests.

The version used is the one in the effective POM, which comes from Maven's super POM when the project does not set it:

```
./mvnw -B -q help:effective-pom -Doutput=/dev/stdout | grep -A1 -E 'maven-(surefire|failsafe)-plugin</artifactId>' | grep -v -- '^--$' | tr -d ' ' | paste - - | sort -u
```

Below the minimum, skip the build and say which version unblocks it (SKILL.md step 2): never upgrade the plugin as part of this change.

## Existing retry mechanisms

A build with any of these is already configured: report it and change nothing (SKILL.md step 3).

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

On Windows, Maven upper-cases the names of `env.*` properties, so a `<CI_VAR>` with lowercase letters (Bamboo's `bamboo_resultsUrl`) never activates the profile there. When the CI agents run Windows, use the upper-case name (`env.BAMBOO_RESULTSURL`); when they run both, or their OS is unknown, add a second profile on the upper-case name, with its own id, `ci-test-retry-<provider>-windows`: Maven refuses two profiles with the same id. A verify on macOS or Linux cannot catch it: say in the pull request that the Windows activation is not verified.

When fail on flaky tests is asked for, add to the same `<properties>`:

```xml
      <surefire.failOnFlakeCount>1</surefire.failOnFlakeCount>
      <failsafe.failOnFlakeCount>1</failsafe.failOnFlakeCount>
```

Add the profile to an existing `<profiles>` block when there is one. A profile activates on a single property, so with several CI variables add one profile per variable, `ci-test-retry-<provider>`, with the same properties.
Leave out the Failsafe properties when no module uses Failsafe.

Activating a profile turns off every `activeByDefault` profile of the same POM: Maven keeps those only while no other profile of that POM is active. Check the POM that would get the profile for `<activeByDefault>true</activeByDefault>`. When there is one, add no profile: pass the properties on every Maven command of the CI pipelines that runs tests instead, e.g. `./mvnw -B verify -Dsurefire.rerunFailingTestsCount=2 -Dfailsafe.rerunFailingTestsCount=2` (plus `-Dsurefire.failOnFlakeCount=1 -Dfailsafe.failOnFlakeCount=1` for fail on flaky tests). CI is then the pipeline itself, not `<CI_VAR>`: say so in the pull request. Verify the CI way with `<CI_VAR>=true` and the same properties: the temporary test needs `<CI_VAR>` to create its marker. That covers the Failsafe commands too. Never change the activation of the existing profile.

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

With the profile, check that it only adds itself to the active ones. Take the lists before the change in a worktree of the base recorded in step 1 (`git worktree add --detach <scratch dir>/base <base>`, as in SKILL.md step 5.2, then `git worktree remove` it), and the lists after in the repository, with the same commands. With several CI variables, run the CI-way list once per variable, with only that one set, on both sides:

```
<CI_VAR>=true ./mvnw -B -q help:active-profiles -Doutput=/dev/stdout
env -u <CI_VAR> ./mvnw -B -q help:active-profiles -Doutput=/dev/stdout
```

Per module, the CI list after is the CI list before plus the `ci-test-retry*` profile of that variable only, and the local list is unchanged. Any other difference is a failure. Comparing with the lists before, not the CI list with the local one, keeps a profile that `<CI_VAR>` turns on or off (`pts-off-on-<provider>`, a `!env.<CI_VAR>` local profile, a displaced `activeByDefault`) out of the way. Profiles from the user's `settings.xml` (`source: external`) show up in both, which is expected.

```
<CI_VAR>=true ./mvnw -B -pl <module> -am test -Dtest=TemporaryFlakyTest -Dsurefire.failIfNoSpecifiedTests=false -Ddevelocity.cache.local.enabled=false -Ddevelocity.cache.remote.enabled=false
```

Next to an `activeByDefault` profile, add the `-D` retry properties to this command and to the Failsafe one, keeping `<CI_VAR>=true`.

Expect `Flakes: 1` in the Surefire summary and `BUILD SUCCESS`. With fail on flaky tests, `BUILD FAILURE` with `There is 1 flake and failOnFlakeCount is set to 1.` The Build Scan shows the test as FLAKY.

The test report shows the retry: `<module>/target/surefire-reports/TEST-<package>.TemporaryFlakyTest.xml` (`failsafe-reports` for Failsafe) has a `<flakyFailure>` in the test case.

```
env -u <CI_VAR> ./mvnw -B -pl <module> -am test -Dtest=TemporaryFlakyTest -Dsurefire.failIfNoSpecifiedTests=false
```

Expect `BUILD FAILURE` with `There are test failures.`, the failure listed once with no `Run 2:` line, and no `<rerunFailure>` in the report: no retry. A retried test that keeps failing shows `Run 1:`, `Run 2:`, ... and a `<rerunFailure>` per retry. Without `mvnw`, use `mvn`.

Failsafe: name the test `TemporaryFlakyIT`, in `src/test/java` of a module using Failsafe, and run:

```
<CI_VAR>=true ./mvnw -B -pl <module> -am verify -Dtest=NONE -Dsurefire.failIfNoSpecifiedTests=false -Dit.test=TemporaryFlakyIT -Dfailsafe.failIfNoSpecifiedTests=false -Dit.failIfNoSpecifiedTests=false -Ddevelocity.cache.local.enabled=false -Ddevelocity.cache.remote.enabled=false
env -u <CI_VAR> ./mvnw -B -pl <module> -am verify -Dtest=NONE -Dsurefire.failIfNoSpecifiedTests=false -Dit.test=TemporaryFlakyIT -Dfailsafe.failIfNoSpecifiedTests=false -Dit.failIfNoSpecifiedTests=false
```

`failsafe.failIfNoSpecifiedTests` exists from Failsafe 3.0.0 and `it.failIfNoSpecifiedTests` before it: passing both keeps an upstream module that runs Failsafe from failing on `-Dit.test` with `-am`, whatever its version. Expect the same as with Surefire: `Flakes: 1` and `BUILD SUCCESS`, then `BUILD FAILURE` with `There are test failures.` and no `Run 2:` line. The report is in `failsafe-reports`.
