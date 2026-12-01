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
- Repository mirrors: replace `gradlePluginPortal()` in `build.gradle` with the mirror, e.g. `maven { url = 'https://repo.acme.com/gradle-plugins' }`. Without a mirror, keep it.

## Configuration

In `ConventionDevelocityGradlePlugin.java`:

- `develocity.getServer().set("<Develocity URL>");`
- `isCi()`: `return environmentVariable("<CI_VAR>").isPresent();`. With several variables, `||` them.

Keep the rest: Build Scans upload in the background except on CI, and the remote build cache is read everywhere and written on CI only. When the user asked for another behavior (no remote cache, `allowUntrusted`, ...), change it here and say so. A Gradle build uses the caches only with `org.gradle.caching=true` in its `gradle.properties`: the plugin configures them, but cannot turn caching on.

## Example build

`examples/gradle/` shows how a build applies the plugin, and the pipelines and the verification use it.

- `settings.gradle`: `id '<group ID>.<plugin name>' version '1.+'`. Keep `mavenLocal()` first in `pluginManagement.repositories`, then the mirror or `gradlePluginPortal()`.
- Add `gradle.properties` with `org.gradle.caching=true`, as every build applying the plugin needs for the caches.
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
env -u <CI_VAR> <item variables> ./gradlew build --rerun-tasks -Dmaven.repo.local=<scratch dir>/m2 <item system properties>
<CI_VAR>=true <item variables> ./gradlew build --rerun-tasks -Dmaven.repo.local=<scratch dir>/m2 <item system properties>
```

`mavenLocal()` and `publishToMavenLocal` both honor `-Dmaven.repo.local`. Expect the Build Scan lines of SKILL.md step 7 in both runs, and on the CI run only `Could not store entry ... in remote build cache: Storing entry at '<Develocity URL>/cache/...'`. When the developer may write to the cache, the store succeeds without a warning: check the remote cache stores in the CI run's Build Scan instead (Performance, Build cache).
