# Gradle: `settings.gradle(.kts)`

```groovy
def isCI = System.getenv('<CI_VAR>') != null
```

```kotlin
val isCI = System.getenv("<CI_VAR>") != null
```

Leave out the sample's `buildCache {}` block. The `develocity-onboarding-build-cache` skill adds the
remote cache, and reuses `isCI` for its store gate.

With several CI providers: `def isCI = ['A', 'B'].any { System.getenv(it) != null }`, or
`val isCI = listOf("A", "B").any { System.getenv(it) != null }`.

## Gradle version

Read the version from `gradle/wrapper/gradle-wrapper.properties`, or `gradle --version` without a
wrapper. Never upgrade Gradle as part of onboarding.

- **Gradle 6 and later**: the settings plugin, as above and below.
- **Gradle 5**: apply `com.gradle.develocity` in the root project's `build.gradle(.kts)` instead of
  the settings file, with the same `develocity {}` configuration
  ([docs](https://docs.develocity.ai/gradle/current/gradle-plugin/#gradle-5-x)). The Develocity build
  cache connector needs Gradle 6: say in the pull request that the build cache skill needs a Gradle
  upgrade first.
- **Gradle 4 and earlier**: the Develocity plugin does not support them. Report the version and
  stop.

## Merging

Merge into an existing settings file rather than replacing it. The order Gradle enforces is
`pluginManagement {}`, then `buildscript {}`, then `plugins {}`, so the `plugins {}` block goes after
whichever of the first two exist and before everything else. The existing `rootProject.name` stays.
If the build has no settings file, create one and add `rootProject.name` matching the directory.

Leave an existing `buildCache {}` block alone, whatever remote it has. Take nothing from the
sample's `gradle.properties`: it holds project decisions, `org.gradle.caching=true` among them.
