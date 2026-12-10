# Gradle

The project is the `convention-develocity-gradle-plugin` sample: a Gradle plugin, applied in the settings of each build, that applies and configures the Develocity and Common Custom User Data plugins. It supports Gradle 5.0 and newer. The sample's `gradle-2-through-4` plugin is left out: say so when the organization still has builds below Gradle 5.

## Files

Sample directory: `convention-develocity-gradle-plugin`.

| From the sample                  | To the project     |
| -------------------------------- | ------------------ |
| `plugins/gradle-5-or-newer/`     | the root           |
| `examples/gradle_6.9_and_later/` | `examples/gradle/` |

Leave the rest out. Write a `.gitignore`:

```
.gradle/
build/
.idea/
.m2/
release-notes.md
release-version.txt
```

## Names

- `settings.gradle`: `rootProject.name = '<artifact ID>'`.
- `build.gradle`: `group = '<group ID>'`. Remove `version = '1.0.0'`: the version moves to the first line of `gradle.properties` (`references/release.md`).
- `build.gradle`, `gradlePlugin`:

  ```groovy
  gradlePlugin {
      plugins {
          develocityConventions {
              id = '<group ID>.<plugin name>'
              displayName = '<Organization> Develocity convention plugin'
              description = 'Applies and configures the Develocity Gradle plugin for <Organization>'
              implementationClass = '<package>.ConventionDevelocityGradlePlugin'
          }
      }
  }
  ```

- Java sources: move `src/main/java/com/myorg/` to `src/main/java/<package as a path>/`, and set `package <package>;` in each file.
- Repository mirrors: replace `gradlePluginPortal()` in `build.gradle` with the mirror, e.g. `maven { url = 'https://repo.acme.com/gradle-plugins' }`. The sample's `settings.gradle` applies the foojay toolchain resolver with no `pluginManagement` block, so it would still resolve from the public Plugin Portal: add one before `plugins { }`. Without a mirror, change neither.

  ```groovy
  pluginManagement {
      repositories {
          maven { url = 'https://repo.acme.com/gradle-plugins' }
      }
  }
  ```

  A mirror covers the plugins only: the Gradle wrapper still downloads from services.gradle.org (point `distributionUrl` in `gradle/wrapper/gradle-wrapper.properties` at the organization's copy when it has one), and foojay downloads a JDK 8 from the vendor when the machine has none. Say so in the README's "Building" section.

## Configuration

In `ConventionDevelocityGradlePlugin.java`:

- `develocity.getServer().set("<Develocity URL>");`
- `isCi()`: `return environmentVariable("<CI_VAR>").isPresent();`. With several variables, `||` them.

- `configureBuildCache`: as `references/build-cache.md` says for the build cache input.

Keep the rest: Build Scans upload in the background except on CI. When the user asked for another behavior (`allowUntrusted`, ...), change it here and say so.

## Example build

`examples/gradle/` shows how a build applies the plugin, and the pipelines and the verification use it.

- `settings.gradle`: `id '<group ID>.<plugin name>' version '1.+'`. Keep `mavenLocal()` first in `pluginManagement.repositories`, then the mirror or `gradlePluginPortal()`.
- With the build cache on CI and local builds, add `gradle.properties` with `org.gradle.caching=true`, as such builds need. With CI only, the commands pass `--build-cache` instead (`references/build-cache.md`); with the cache off, add nothing.
- Add `src/main/java/example/Example.java`, so the build has a cacheable task:

  ```java
  package example;

  public class Example {
  }
  ```

## Verify

```bash
./gradlew build publishToMavenLocal -Dmaven.repo.local=<scratch dir>/m2
cd examples/gradle
env -u <CI_VAR> <item variables> ./gradlew build --rerun-tasks --no-build-cache -Dmaven.repo.local=<scratch dir>/m2 <item system properties>
<CI_VAR>=true <item variables> ./gradlew build --rerun-tasks --no-build-cache -Dmaven.repo.local=<scratch dir>/m2 <item system properties>
```

`mavenLocal()` and `publishToMavenLocal` both honor `-Dmaven.repo.local`. Expect the Build Scan lines of SKILL.md step 7 in both runs, then run the checks of `references/build-cache.md`.
