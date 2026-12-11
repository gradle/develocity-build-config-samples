# Maven

## Connected to Develocity

`.mvn/extensions.xml` declares `com.gradle:develocity-maven-extension` and `.mvn/develocity.xml` sets a server URL.
`com.gradle:gradle-enterprise-maven-extension` instead is not supported.

## Versions supported

Surefire or Failsafe 2.22.2+, Java 8+.

## Minimum extension version

1.21, for the configuration below.

## Latest extension version

```
curl -s https://repo1.maven.org/maven2/com/gradle/develocity-maven-extension/maven-metadata.xml
```

Take `<release>`.

## Compatibility with the Develocity server

https://docs.develocity.ai/current/miscellaneous/compatibility/#maven_extension_develocity_compatibility

## Keys file

`$HOME/.m2/.develocity/keys.properties`

## Test goals

Each `surefire:test` and `failsafe:integration-test` execution, per module. The baseline scan lists the ones that ran.

## Verification build

```
./mvnw clean <verification task> --fail-at-end -Ddevelocity.cache.local.enabled=false -Ddevelocity.cache.remote.enabled=false -Dscan -Dscan.tag.<tag>
```

`-Dscan` publishes a Build Scan even when the project only publishes on CI. When a goal execution of the Tasks input is bound to a phase after the verification task, run up to that phase instead. Without `mvnw`, use `mvn`.

## Test performance

```
GET /api/builds/{id}/maven-test-performance?availabilityWaitTimeoutSecs=120
```

Call it as shown in `references/develocity.md`. The tasks are under `testGoals`.

## Load check

```
./mvnw -B help:effective-pom -pl <module> | sed -n '/<distribution>/,/<\/distribution>/p'
```

Its `<enabled>` must read `true`. With the enable condition, run it once with `<CI_VAR>=true` and once with `env -u <CI_VAR>`: it must read `true`, then `false`.

## JUnit Platform

https://maven.apache.org/surefire/maven-surefire-plugin/examples/junit-platform.html#configuring-junit-platform

JUnit 4 tests also need `org.junit.vintage:junit-vintage-engine` as a test dependency, with a version: from the JUnit BOM the project already imports in `dependencyManagement`, else explicitly the latest 5.x when the tests run below Java 17 (JUnit 6 needs Java 17), else the latest.

Surefire's and Failsafe's `groups` and `excludedGroups`, which name JUnit 4 categories, keep working: the Vintage engine exposes each category as a tag named after its fully qualified class name. Check that the goal runs as many test classes as in the baseline.

TestNG tests run on the JUnit Platform through the [TestNG engine](https://github.com/junit-team/testng-engine), which needs TestNG 6.14.3+ and JUnit Platform 1.5+: skip a goal on an older TestNG (skipped: TestNG below 6.14.3). Surefire 3.6.0 and newer run every test through the JUnit Platform and add the engine themselves. Below 3.6.0, add `org.junit.support:testng-engine` as a test dependency, with its latest version, or the goal runs no test. Surefire 3.0 to 3.5 pick the JUnit Platform provider once `junit-platform-commons` is on the classpath. On 2.22.x, never upgrade Surefire: add `org.apache.maven.surefire:surefire-junit-platform:<plugin version>` as a dependency of that module's plugin, which forces the JUnit Platform provider; it is reverted with the goal, and listed in the pull request. That dependency, like `testng-engine` on Surefire 3.0 to 3.5 (it brings `junit-platform-commons`), switches every Surefire and Failsafe execution of the module to the JUnit Platform, since plugin dependencies cannot be set per execution: skip a TestNG goal when another execution of its module must stay on TestNG, one that gets no TD or runs `suiteXmlFiles` (skipped: TestNG module shared). Below 3.6.0, the JUnit Platform provider turns `groups` and `excludedGroups` into tag filters, which skip `@BeforeGroups` and take no wildcards: carry them over as the engine's `testng.groups` and `testng.excludedGroups` configuration parameters instead, and remove them. 3.6.0+ maps them itself. TestNG `properties` (listeners, parallel) become the engine's configuration parameters `testng.listeners`, `testng.parallel` and `testng.threadCount`, in `configurationParameters`. The engine does not run `suiteXmlFiles`: skip a goal that uses them (skipped: TestNG suites). The class count check of step 5.3.3 catches a goal that runs fewer tests than before.

## TD configuration

In the `configuration` of `maven-surefire-plugin` or `maven-failsafe-plugin` (same block), or of a single `execution` when only that one is selected.
If a `<properties>` block already exists, add `<distribution>` to it.

```xml
<plugin>
  <artifactId>maven-surefire-plugin</artifactId>
  <configuration>
    <properties>
      <distribution>
        <enabled>${td.enabled}</enabled>
        <maxLocalExecutors>2</maxLocalExecutors>      <!-- only when given -->
        <maxRemoteExecutors>4</maxRemoteExecutors>    <!-- only when given -->
        <remoteExecutionPreferred>true</remoteExecutionPreferred> <!-- only while verifying -->
        <requirements combine.children="append">     <!-- only when given -->
          <requirement>os=linux</requirement>
        </requirements>
        <localOnly>                                   <!-- only when given or needed -->
          <includeClasses combine.children="append">
            <include>com.example.FooTest</include>
          </includeClasses>
          <includeAnnotationClasses combine.children="append"> <!-- Quarkus only -->
            <include>io.quarkus.test.junit.QuarkusIntegrationTest</include>
          </includeAnnotationClasses>
        </localOnly>
      </distribution>
    </properties>
  </configuration>
</plugin>
```

Set `td.enabled` once, in the `<properties>` of the POM every module with a TD task inherits from: the parent POM in the repository, the top-most one the modules share when the root is only an aggregator. With a single module, or with modules whose only parent is outside the repository (e.g. `spring-boot-starter-parent`), set it in each of those modules' POM. Its value is `true` with the default condition. With the enable condition, `false` there and `true` in a profile of that same POM, activated by `<property><name>env.<CI_VAR></name></property>`. A profile activates on a single property: with several CI variables, add one profile per variable, each setting `td.enabled` to `true`. Activating a profile turns off every `activeByDefault` profile of the same POM: when that POM has one, add no profile, and pass `-Dtd.enabled=true` on the Maven command of the CI pipeline instead. CI is then the pipeline itself, not `<CI_VAR>`: say so in the pull request, and run the load check with and without `-Dtd.enabled=true`.
`combine.children="append"` keeps the entries of the parent's `pluginManagement` when a module adds its own: without it, Maven merges list items by position, and the module's entries replace the parent's.
Escape `<` and `>` in requirements (`memory&gt;=2Gi`).
On Windows, Maven upper-cases the names of environment variables, so a profile on a variable with lowercase letters (e.g. `env.bamboo_resultsUrl`) never activates on a Windows agent: TD stays off there. Say so in the pull request when CI has Windows agents.

Put it in the module's own POM. When every test goal has a similar configuration, move the common part to the parent POM's `pluginManagement`, once for each of the two plugins used.

What differs between modules, e.g. their own `localOnly` patterns or requirements, stays in the module's plugin `configuration`.

## Predictive Test Selection

To turn PTS off on a goal while verifying, when the project has no switch of its own (SKILL.md step 3), in the same `<properties>` as `<distribution>`:

```xml
<predictiveSelection>
  <enabled>false</enabled>
</predictiveSelection>
```

## Quarkus

Maven extension 2.4.0+, Quarkus 3.31.1+: https://docs.develocity.ai/test-distribution/#maven-2. Below either, `@QuarkusTest` classes stay `localOnly`.
