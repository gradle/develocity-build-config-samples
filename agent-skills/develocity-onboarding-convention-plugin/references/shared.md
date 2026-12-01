# Gradle and Maven

The project is the `convention-develocity-shared` sample: a Gradle plugin and a Maven extension built by one Gradle build, sharing their configuration in a common module. The plugin supports Gradle 5.0 and newer, the extension Maven 3.3.1 and newer.

## Files

Sample directory: `convention-develocity-shared`.

| From the sample                            | To the project                       |
| ------------------------------------------ | ------------------------------------ |
| everything but `examples/`                 | the root                             |
| `convention-develocity-common/`            | `<artifact ID>-common/`              |
| `convention-develocity-gradle-plugin/`     | `<artifact ID>-gradle-plugin/`       |
| `convention-develocity-maven-extension/`   | `<artifact ID>-maven-extension/`     |
| `examples/gradle_6.9_and_later/`           | `examples/gradle/`                   |
| `examples/maven_3/`                        | `examples/maven/`                    |

Leave `examples/gradle_5/` and `examples/gradle_6/` out. Write a `.gitignore`:

```
.gradle/
build/
target/
**/.mvn/.develocity/
.idea/
release-notes.md
release-version.txt
```

## Names

- `settings.gradle.kts`: `rootProject.name = "<artifact ID>"`, and the three `include(...)` with the new directory names.
- `gradle.properties`: `group=<group ID>`. The version is `references/release.md`'s.
- `buildSrc/src/main/kotlin/`: rename `com.myorg.java-conventions.gradle.kts` and `com.myorg.publishing-conventions.gradle.kts` to `<group ID>.java-conventions.gradle.kts` and `<group ID>.publishing-conventions.gradle.kts`, and their `id(...)` in the three module build files.
- `<artifact ID>-gradle-plugin/build.gradle.kts`:

  ```kotlin
  gradlePlugin {
      plugins {
          create("develocityConventions") {
              id = "<group ID>.<artifact ID>"
              displayName = "<Organization> Develocity convention plugin"
              description = "Applies and configures the Develocity Gradle plugin for <Organization>"
              implementationClass = "<package>.ConventionDevelocityGradlePlugin"
          }
      }
  }
  ```

  `<Organization>` is the last part of the group ID, capitalized (`com.acme` gives `Acme`), unless the user named it.
- `<artifact ID>-maven-extension/build.gradle.kts`: the `implementation(project(":convention-develocity-common"))` with the new name. Same in the Gradle plugin module.
- `<artifact ID>-maven-extension/src/main/resources/META-INF/plexus/components.xml`: `<implementation><package>.ConventionDevelocityListener</implementation>` and `<description>Configures the Develocity Maven extension for <Organization></description>`.
- Java sources of the three modules: move `src/main/java/com/myorg/` to `src/main/java/<package as a path>/`, keeping `configurable/` under it, and replace `com.myorg` with `<package>` in every `package` and `import` line.
- Repository mirrors: replace `gradlePluginPortal()` and `mavenCentral()` in `settings.gradle.kts` and `buildSrc/build.gradle.kts` with the mirrors. Without mirrors, keep them.

## Configuration

In `<artifact ID>-common/.../DevelocityConventions.java`, shared by the plugin and the extension:

- `develocity.setServer("<Develocity URL>");`
- `isCi()`: `return context.environmentVariable("<CI_VAR>").isPresent();`. With several variables, `||` them.

Keep the rest: Build Scans upload in the background except on CI, and the remote build cache is read everywhere and written on CI only.

## Example builds

- `examples/gradle/settings.gradle.kts`: `id("<group ID>.<artifact ID>") version "1.+"`, with `mavenLocal()` first in `pluginManagement.repositories`. Add `src/main/java/example/Example.java` (`package example; public class Example {}`), so the build has a cacheable task.
- `examples/maven/.mvn/extensions.xml`: `<groupId><group ID></groupId>`, `<artifactId><artifact ID>-maven-extension</artifactId>`, `<version>(,2.0.0)</version>`. `examples/maven/pom.xml`: `<groupId><group ID>.example</groupId>`.

## Verify

```bash
./gradlew build publishToMavenLocal -Dmaven.repo.local=<scratch dir>/m2
cd examples/gradle
<CI_VAR>=true ./gradlew build --build-cache --rerun-tasks -Dmaven.repo.local=<scratch dir>/m2
env -u <CI_VAR> ./gradlew build --build-cache --rerun-tasks -Dmaven.repo.local=<scratch dir>/m2
cd ../maven
<CI_VAR>=true ./mvnw -B clean verify -Dmaven.repo.local=<scratch dir>/m2
env -u <CI_VAR> ./mvnw -B clean verify -Dmaven.repo.local=<scratch dir>/m2
```

Expect what `references/gradle.md` and `references/maven.md` describe for their example.
