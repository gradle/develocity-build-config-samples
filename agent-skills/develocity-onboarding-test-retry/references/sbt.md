# sbt

Manual: https://docs.develocity.ai/sbt/current/sbt-plugin/#using_test_retry

## Connected to Develocity

`project/plugins.sbt` adds `com.gradle` % `sbt-develocity`, and `build.sbt` sets a server URL in `develocityConfiguration`.
`sbt-gradle-enterprise` instead is not supported.

## Minimum versions

sbt-develocity 1.2, the first with `testRetry` and `withTestRetry` (1.0 and 1.1 only have `testRetryConfiguration`). Below, say which upgrade unblocks it. Retrying only the failed test cases, rather than the whole class, needs:

| Framework  | Minimum version                    |
| ---------- | ---------------------------------- |
| ScalaTest  | any                                |
| JUnit      | junit-interface 0.13.3             |
| MUnit      | 1.0.0-M3                           |
| Specs2     | 4.20.5 or 5.5.1                    |
| ZIO Test   | 2.1.0                              |

Below these, ScalaCheck and µTest retry the whole class: fine, but say so in the pull request.

## Existing retry mechanisms

A build with any of these is already configured: report it and change nothing (SKILL.md step 3).

- `develocityConfiguration` with `.withTestRetry(...)`, or `.withTestRetryConfiguration(...)` on 1.0 and 1.1: report it as configured, whatever the plugin version, never as needing an upgrade.
- `Test / testOptions += Tests.Argument(...)` retry arguments, or a custom `testOnly` wrapper that reruns failures.

A ScalaTest `Retries` trait or `@Retryable` tag on specific suites is not a build-wide retry: leave them alone and mention them in the pull request.

## Configuration

In `build.sbt`, at the top level. When `build.sbt` already has a `ThisBuild / develocityConfiguration ~=` block, add `.withTestRetry(...)` to its chain instead of a second block. When it already defines `isCI`, with or without such a block, reuse it and add no second `val isCI`: sbt refuses to load a duplicate. Never edit it, since other settings read it (background upload, the build cache): when it misses a CI variable, OR that in the retry's own condition only, `.withMaxRetries(if (isCI || sys.env.contains("JENKINS_URL")) 2 else 0)`. Without one:

```scala
val isCI = sys.env.contains("<CI_VAR>")

ThisBuild / develocityConfiguration ~= { previous =>
  previous
    .withTestRetry(
      previous.testRetry
        .withMaxRetries(if (isCI) 2 else 0)
    )
}
```

With several CI variables: `val isCI = Seq("A", "B").exists(sys.env.contains)`.
Add `.withFlakyTestPolicy(FlakyTestPolicy.Fail)` only when fail on flaky tests is asked for: `DoNotFail` is the default.

## Temporary flaky test

ScalaTest, in `src/test/scala` of a project:

```scala
package <package of the existing tests>

import java.nio.file.{Files, Paths}
import org.scalatest.funsuite.AnyFunSuite

class TemporaryFlakyTest extends AnyFunSuite {
  test("fails on the first attempt") {
    val marker = Paths.get("target", "temporary-flaky-test.marker")
    if (!Files.deleteIfExists(marker)) { // a retry deletes it and passes
      if (sys.env.contains("<CI_VAR>")) {
        Files.createDirectories(marker.getParent)
        Files.createFile(marker)
      }
      fail("Fails on the first attempt only")
    }
  }
}
```

The marker is only created on CI, and the retry deletes it, so no run leaves it behind. It is relative to the directory the tests run in: the sbt root, or the project's directory when `Test / fork` is on. Adapt to the framework the project uses (MUnit `munit.FunSuite` with `fail(...)`, JUnit 4 through junit-interface, Specs2, ...), keeping the class name.

## Verify

```
<CI_VAR>=true sbt 'set ThisBuild / develocityConfiguration ~= (c => c.withBuildCache(c.buildCache.withLocal(c.buildCache.local.withEnabled(false)).withRemote(c.buildCache.remote.withEnabled(false))))' "<project>/testOnly *TemporaryFlakyTest"
```

The `set` command turns the local and remote build cache off for every CI-way run, the final one included: nothing is read from or stored in a cache, whatever condition `build.sbt` uses. It only lasts for that sbt session. `<project>` is the project id, e.g. `root` for `lazy val root = (project in file("."))`. Expect the test failed, then `All tests passed after retry, indicating that some tests are flaky.` and `[success]`. With fail on flaky tests, `[error]` after `This build is configured to reject flaky tests.` The Build Scan shows it as FLAKY.

```
env -u <CI_VAR> sbt "<project>/testOnly *TemporaryFlakyTest"
```

The console is the evidence: the XML report in `target/test-reports` only keeps the last attempt.

Expect a non-zero exit code and the test failed once: no retry. The single summary depends on the framework: ScalaTest prints one `Tests: succeeded 0, failed 1` and `[error] Failed tests:`; MUnit and junit-interface print one `[error] Failed: Total 1, Failed 1` instead. A retried test that keeps failing prints its failure once per attempt. junit-interface prints `[error] Test ... failed` lines on the passing CI run too, so they prove nothing.
