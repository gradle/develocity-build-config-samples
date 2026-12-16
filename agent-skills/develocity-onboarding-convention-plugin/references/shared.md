# Gradle and Maven

The project is the `convention-develocity-shared` sample: a Gradle plugin and a Maven extension built by one Gradle build, sharing their configuration in a common module. The plugin supports Gradle 5.0 and newer, the extension Maven 3.3.1 and newer.

## Files

Sample directory: `convention-develocity-shared`.

| From the sample                            | To the project                   |
| ------------------------------------------ | -------------------------------- |
| everything but `examples/` and `README.md` | the root                         |
| `convention-develocity-common/`            | `<artifact ID>-common/`          |
| `convention-develocity-gradle-plugin/`     | `<artifact ID>-gradle-plugin/`   |
| `convention-develocity-maven-extension/`   | `<artifact ID>-maven-extension/` |
| `examples/gradle_6.9_and_later/`           | `examples/gradle/`               |
| `examples/maven_3/`                        | `examples/maven/`                |

Leave `examples/gradle_5/` and `examples/gradle_6/` out. Write a `.gitignore`:

```
.gradle/
.kotlin/
build/
target/
**/.mvn/.develocity/
.idea/
.m2/
release-notes.md
release-version.txt
```

## Names

- `settings.gradle.kts`: `rootProject.name = "<artifact ID>"`, and the three `include(...)` with the new directory names.
- `gradle.properties`: `group=<group ID>`, and the version of `references/release.md`.
- `buildSrc/src/main/kotlin/`: rename `com.myorg.java-conventions.gradle.kts` and `com.myorg.publishing-conventions.gradle.kts` to `<group ID>.java-conventions.gradle.kts` and `<group ID>.publishing-conventions.gradle.kts`, and their `id(...)` in the three module build files.
- `<artifact ID>-gradle-plugin/build.gradle.kts`:

  ```kotlin
  gradlePlugin {
      plugins {
          create("develocityConventions") {
              id = "<group ID>.<plugin name>"
              displayName = "<Organization> Develocity convention plugin"
              description = "Applies and configures the Develocity Gradle plugin for <Organization>"
              implementationClass = "<package>.ConventionDevelocityGradlePlugin"
          }
      }
  }
  ```

- `<artifact ID>-maven-extension/build.gradle.kts`: the `implementation(project(":convention-develocity-common"))` with the new name. Same in the Gradle plugin module.
- `<artifact ID>-maven-extension/src/main/resources/META-INF/plexus/components.xml`: `<implementation><package>.ConventionDevelocityListener</implementation>` and `<description>Configures the Develocity Maven extension for <Organization></description>`.
- Java sources of the three modules: move `src/main/java/com/myorg/` to `src/main/java/<package as a path>/`, keeping `configurable/` under it, and replace `com.myorg` with `<package>` in every `package` and `import` line.
- Repository mirrors: replace `gradlePluginPortal()` and `mavenCentral()` in `settings.gradle.kts`, `buildSrc/build.gradle.kts` and `examples/gradle/settings.gradle.kts` with the mirrors, keeping `mavenLocal()` first in the example. buildSrc does not inherit the root `pluginManagement`, so its `kotlin-dsl` plugin would still resolve from the public Plugin Portal: write `buildSrc/settings.gradle.kts` with the same block:

  ```kotlin
  pluginManagement {
      repositories {
          maven { url = uri("<Plugin Portal mirror>") }
      }
  }
  ```

  Point `distributionUrl` in `examples/maven/.mvn/wrapper/maven-wrapper.properties` at the Maven Central mirror, as `references/maven.md` says. Without mirrors, change none of them.

## Configuration

In `<artifact ID>-common/.../DevelocityConventions.java`, shared by the plugin and the extension:

- `develocity.setServer("<Develocity URL>");`
- `isCi()`: `return context.environmentVariable("<CI_VAR>").isPresent();`. With several variables, `||` them.

- `configureBuildCache`: as `references/build-cache.md` says for the build cache input, for both tools.

Keep the rest: Build Scans upload in the background except on CI.

## Example builds

- `examples/gradle/settings.gradle.kts`: `id("<group ID>.<plugin name>") version "1.+"`, with `mavenLocal()` first in `pluginManagement.repositories`, then the mirror or `gradlePluginPortal()`. Add `gradle.properties` with `org.gradle.caching=true` only for the build cache on CI and local builds (`references/gradle.md`), and `src/main/java/example/Example.java` (`package example; public class Example {}`), so the build has a cacheable task.
- `examples/maven/.mvn/extensions.xml`: `<groupId><group ID></groupId>`, `<artifactId><artifact ID>-maven-extension</artifactId>`, `<version>(,2.0.0)</version>`. `examples/maven/pom.xml`: `<groupId><group ID>.example</groupId>`, `<artifactId>example-build</artifactId>`, `<name><Organization> Develocity convention extension example</name>`, and add the same `Example.java` under `src/main/java/example/`, and `<maven.compiler.release>8</maven.compiler.release>` to the `pom.xml` properties.

## Verify

```bash
./gradlew build publishToMavenLocal -Dmaven.repo.local=<scratch dir>/m2
```

Then run each example as `references/gradle.md` and `references/maven.md` show, local way first:

```bash
cd examples/gradle
env -u <CI_VAR> <item variables> ./gradlew build --rerun-tasks --no-build-cache -Dmaven.repo.local=<scratch dir>/m2 <item system properties>
<CI_VAR>=true <item variables> ./gradlew build --rerun-tasks --no-build-cache -Dmaven.repo.local=<scratch dir>/m2 <item system properties>
cd ../maven
env -u <CI_VAR> <item variables> ./mvnw -B clean verify -Dmaven.repo.local=<scratch dir>/m2 -Ddevelocity.cache.local.enabled=false -Ddevelocity.cache.remote.enabled=false <item system properties>
<CI_VAR>=true <item variables> ./mvnw -B clean verify -Dmaven.repo.local=<scratch dir>/m2 -Ddevelocity.cache.local.enabled=false -Ddevelocity.cache.remote.enabled=false <item system properties>
```

Expect what `references/gradle.md` and `references/maven.md` describe for their example.

## The cost of this layout

One Gradle build produces both artifacts, through the common module, a `configurable/` layer of interfaces, and a Gradle and a Maven adapter for each. A team that only maintains Maven builds still maintains this Gradle build, and a setting the `configurable/` layer does not cover yet (Predictive Test Selection, Test Distribution, test retry) needs a new interface plus both adapters, where two separate projects would need one edit each. It pays off when the organization has both tools and wants one configuration for both. The README's "Changing the configuration" section says how a setting is added.
