# Gradle

## Connected to Develocity

The `com.gradle.develocity` plugin is applied, with a `server` set: in `settings.gradle(.kts)`, the root `build.gradle(.kts)` on Gradle 5, a convention plugin, or an init script.
`com.gradle.enterprise` instead is not supported. Neither is a project connected only through an init script: the TD configuration goes in the build files, where the `develocity` extension is then not available.

## Versions supported

Gradle 5.4+, Java 8+.

## Minimum plugin version

3.17, for the DSL below.

## Latest plugin version

```
curl -s https://plugins.gradle.org/m2/com/gradle/develocity/com.gradle.develocity.gradle.plugin/maven-metadata.xml
```

Take `<release>`.

## Compatibility with the Develocity server

https://docs.develocity.ai/current/miscellaneous/compatibility/#gradle_plugin_develocity_compatibility

## Keys file

`${GRADLE_USER_HOME:-$HOME/.gradle}/develocity/keys.properties`

## Test tasks

Every task of type `Test` (subclasses included), Android unit test tasks too (see Android). The baseline scan lists the ones that ran.

## Verification build

```
./gradlew --no-build-cache --continue clean <verification task> <given tasks> --scan -Dscan.tag.<tag>
```

`<given tasks>` are the tasks of the Tasks input that the verification task does not run, e.g. an `integrationTest` task not wired into `check`. `--scan` publishes a Build Scan even when the project only publishes on CI. Without `gradlew`, use `gradle`.

## Test performance

```
GET /api/builds/{id}/gradle-test-performance?availabilityWaitTimeoutSecs=120
```

Call it as shown in `references/develocity.md`. The tasks are under `testTasks`.

## Load check

```
./gradlew <test task paths> --dry-run
```

`<test task paths>` are the test tasks with TD, e.g. `:app:test :service:integrationTest`. They must be in the command, so their TD configuration is evaluated. It must succeed. This catches configuration errors, but the enable condition is only read when the tests run, so its value is not shown.

With verification skipped, no test runs, and `--dry-run` does not resolve the test classpath: also resolve it for each project with a TD task, with no `FAILED` in the output:

```
./gradlew :<project>:dependencies --configuration <source set>RuntimeClasspath
```

For an Android unit test task, the configuration is `<variant>UnitTestRuntimeClasspath`, e.g. `debugUnitTestRuntimeClasspath`.

## JUnit Platform

https://docs.gradle.org/current/userguide/java_testing.html#using_junit5

```kotlin
tasks.test {
    useJUnitPlatform()
}
```

JUnit 4 tests also need the Vintage engine, with a version: through the JUnit BOM the project already uses, else the latest 5.x when the tests run below Java 17 (JUnit 6 needs Java 17), else the latest.

```kotlin
dependencies {
    testImplementation(platform("org.junit:junit-bom:<version>"))
    testRuntimeOnly("org.junit.vintage:junit-vintage-engine")
    testRuntimeOnly("org.junit.platform:junit-platform-launcher") // Gradle 9+
}
```

Gradle 9 no longer provides the JUnit Platform launcher: add it whenever a task is moved to the JUnit Platform.

A task that filters JUnit 4 categories (`useJUnit { includeCategories(...); excludeCategories(...) }`) loses the filter with `useJUnitPlatform()`, so excluded tests would start running. Carry it over: the Vintage engine exposes each category as a tag named after its fully qualified class name.

```kotlin
tasks.test {
    useJUnitPlatform {
        includeTags("com.example.SlowTests")
        excludeTags("com.example.FlakyTests")
    }
}
```

Check that the task runs as many test classes as in the baseline.

A TestNG task (`useTestNG()`) runs on the JUnit Platform through the [TestNG engine](https://github.com/junit-team/testng-engine), which supports TestNG 6.14.3 and newer: add it with its latest version, or the task runs no test. Carry the `useTestNG { }` options over as the engine's configuration parameters, set as system properties of the task: groups as `testng.groups` and `testng.excludedGroups` (which, unlike tags, keep `@BeforeGroups` and wildcards working), listeners as `testng.listeners`, parallel execution as `testng.parallel` and `testng.threadCount`.

```kotlin
dependencies {
    testRuntimeOnly("org.junit.support:testng-engine:<version>")
}

tasks.test {
    useJUnitPlatform()
    systemProperty("testng.groups", "fast")           // was useTestNG { includeGroups("fast") }
    systemProperty("testng.excludedGroups", "broken") // was excludeGroups("broken")
}
```

The engine does not run `testng.xml` suites: skip a task that uses them (skipped: TestNG suites). Its README names the JUnit Platform versions it is built against: with a newer JUnit than that, check it is supported. The class count check of step 5.3.3 catches a task that runs fewer tests than before.

## TD configuration

The `develocity.testDistribution` extension is available on every `Test` task once the `com.gradle.develocity` plugin is applied (settings file on Gradle 6+, root build file on Gradle 5). A convention plugin also needs `com.gradle:develocity-gradle-plugin` on its own classpath to compile against it.

```kotlin
tasks.named<Test>("test").configure {
    develocity.testDistribution {
        enabled.set(true)                                   // or providers.environmentVariable("<CI_VAR>").map { true }.orElse(false)
        maxLocalExecutors.set(2)                            // only when given
        maxRemoteExecutors.set(4)                           // only when given
        remoteExecutionPreferred.set(true)                  // only while verifying
        requirements.set(setOf("os=linux"))                 // only when given
        localOnly {
            includeClasses.addAll("com.example.FooTest")    // only when given or needed
            includeAnnotationClasses.addAll("io.quarkus.test.junit.QuarkusIntegrationTest") // Quarkus only
        }
    }
}
```

```groovy
tasks.named('test', Test).configure {
    develocity.testDistribution {
        enabled = true
        maxLocalExecutors = 2
        maxRemoteExecutors = 4
        remoteExecutionPreferred = true
        requirements = ['os=linux']
        localOnly {
            includeClasses.addAll(['com.example.FooTest'])
            includeAnnotationClasses.addAll(['io.quarkus.test.junit.QuarkusIntegrationTest'])
        }
    }
}
```

When every test task has a similar configuration, move the common part to the convention plugin that configures the test tasks, if there is one, with `tasks.withType<Test>().configureEach`. The test tasks of projects that do not apply it keep their configuration in their own build file. Without such a plugin, use the root build file:

```kotlin
subprojects {
    tasks.withType<Test>().configureEach {
        develocity.testDistribution {
            enabled.set(providers.environmentVariable("<CI_VAR>").map { true }.orElse(false)) // or true
        }
    }
}
```

```groovy
subprojects {
    tasks.withType(Test).configureEach {
        develocity.testDistribution {
            enabled = providers.environmentVariable('<CI_VAR>').map { true }.orElse(false) // or true
        }
    }
}
```

With several CI variables: `providers.environmentVariable("A").orElse(providers.environmentVariable("B")).map { true }.orElse(false)`.

Read environment variables through `providers` (Gradle 6.1+; below, use `System.getenv("<CI_VAR>") != null`), and do not reference `project` inside the task configuration, so it stays compatible with the configuration cache. Use `allprojects` instead when the root project has tests too.

What differs between tasks, e.g. their own `localOnly` patterns or requirements, stays in the task's project build file. In Groovy, add to the `localOnly` lists with `addAll`: an assignment replaces the patterns set in the shared place:

```kotlin
tasks.named<Test>("test").configure {
    develocity.testDistribution {
        localOnly {
            includeClasses.addAll("com.example.FooTest")
        }
    }
}
```

```groovy
tasks.named('test', Test).configure {
    develocity.testDistribution {
        localOnly {
            includeClasses.addAll(['com.example.FooTest'])
        }
    }
}
```

## Predictive Test Selection

To turn PTS off on a task while verifying, when the project has no switch of its own (SKILL.md step 3):

```kotlin
develocity.predictiveTestSelection {
    enabled.set(false)
}
```

In the same `tasks.named<Test>(...)` block as the TD configuration; Groovy: `enabled = false`.

## Android

The Android Gradle plugin registers its unit test tasks (`test<Variant>UnitTest`, e.g. `testDebugUnitTest`) after the build script is evaluated: `tasks.named("testDebugUnitTest")` fails with `Task with name 'testDebugUnitTest' not found`. Configure them lazily, by name, wherever the snippets above use `tasks.named` or `tasks.test`. `test` is the plugin's lifecycle task there, not a `Test`: `tasks.test { useJUnitPlatform() }` fails. When the task needs the JUnit Platform change, it goes in the same block, as below, with the Vintage engine in `testImplementation` for JUnit 4 tests, which most Android unit tests are:

```kotlin
tasks.withType<Test>().configureEach {
    if (name == "testDebugUnitTest") {
        useJUnitPlatform()
        develocity.testDistribution {
            enabled.set(true)
        }
    }
}
```

```groovy
tasks.withType(Test).configureEach {
    if (name == 'testDebugUnitTest') {
        useJUnitPlatform()
        develocity.testDistribution {
            enabled = true
        }
    }
}
```

Instrumented tests (`connected<Variant>AndroidTest`) are not `Test` tasks: TD does not run them. Unit tests that use Robolectric download its Android jars at run time: an agent needs access to them, or the project's offline setup.

## Quarkus

Gradle plugin 4.5.0+, Quarkus 3.31.1+: https://docs.develocity.ai/test-distribution/#gradle-2. Below either, `@QuarkusTest` classes stay `localOnly`.
