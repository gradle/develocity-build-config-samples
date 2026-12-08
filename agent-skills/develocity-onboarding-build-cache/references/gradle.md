# Gradle: `settings.gradle(.kts)`, the CI commands, `gradle.properties`

## Connected

The `com.gradle.develocity` plugin and a `develocity {}` block in `settings.gradle(.kts)`.

## Floors

Read the version from `gradle/wrapper/gradle-wrapper.properties`, or `gradle --version` without a
wrapper.

- **Gradle 6 or later**: the Develocity build cache connector needs it. On Gradle 5 (the plugin in
  the root `build.gradle(.kts)`), skip the build: upgrading Gradle unblocks it.
- **Gradle 7.5.1 or later** when the configuration cache is on (`org.gradle.configuration-cache=true`,
  or `org.gradle.unsafe.configuration-cache=true` on older versions).

## Current state

Look in the settings file, `gradle.properties`, the CI commands and the scripts they call:

| Found | Means |
| --- | --- |
| No `buildCache {}` block, or one without a remote | no remote cache: the normal case |
| `remote(develocity.buildCache)` | the Develocity cache is already configured: review it |
| `remote(HttpBuildCache)` pointing at the Develocity server's `/cache/` | the Develocity cache through Gradle's generic connector: review it, and propose `develocity.buildCache` instead |
| `remote(HttpBuildCache)` or another type pointing elsewhere | another remote cache: step 2 |
| `org.gradle.caching=true` in `gradle.properties` | Gradle's build cache is on for every build already; the *Local builds* input does not apply |
| `org.gradle.caching=false`, `--no-build-cache`, `-Dorg.gradle.caching=false` | turned off on purpose, maybe: step 2 |
| `local { isEnabled = false }` | the local cache turned off: leave it, unless the user asks |

## Configuration

```kotlin
val isCI = System.getenv("<CI_VAR>") != null
val hasAccessKey = !System.getenv("DEVELOCITY_ACCESS_KEY").isNullOrEmpty()

buildCache {
    remote(develocity.buildCache) {
        isPush = isCI && hasAccessKey
    }
}
```

```groovy
def isCI = System.getenv('<CI_VAR>') != null
def accessKey = System.getenv('DEVELOCITY_ACCESS_KEY')

buildCache {
    remote(develocity.buildCache) {
        push = isCI && accessKey != null && !accessKey.isEmpty()
    }
}
```

With several CI providers: `val isCI = listOf("A", "B").any { System.getenv(it) != null }`, or
`def isCI = ['A', 'B'].any { System.getenv(it) != null }`.

The local cache, and reading from the remote one, are on by default: nothing to add for them.

With Develocity Edge, add `edgeDiscovery = true` to the `develocity {}` block (plugin 3.19 or
later); the connector above then uses the discovered Edge. A build that already uses a Build Cache
Node keeps its `server = "<node URL>"` inside `remote(develocity.buildCache)`, without any path.

## Merging

- Reuse the `isCI` value the settings file already has; `develocity-onboarding` writes one. It must
  test `<CI_VAR>` (step 3).
- `buildCache {}` goes after the `develocity {}` block, which defines `develocity.buildCache`. When
  the file already has a `buildCache {}` block, add the `remote` to it rather than a second block.

## Gradle's switch

`org.gradle.caching` turns Gradle's build cache on; without it, the configuration above does
nothing.

- **Already `true`** in `gradle.properties`: nothing to add.
- ***Local builds* yes**: add `org.gradle.caching=true` to `gradle.properties`, creating it if
  needed. Add only that line.
- ***Local builds* no** (the default): add `--build-cache` to each Gradle command in CI that builds
  or tests, wherever it is: the pipeline file, a script it calls, the `arguments` of an older
  `gradle/gradle-build-action`. Skip commands that build nothing (`--version`, `wrapper`, `help`),
  and release, publish and deploy commands (step 5). Developers turn the cache on for one build with
  `--build-cache`, and for every build later with `org.gradle.caching=true`.

## Checks

| Check | Command | Expect |
| --- | --- | --- |
| Loads | `./gradlew help --no-scan` | succeeds |
| Fork-like CI build | `<CI_VAR>=1 DEVELOCITY_ACCESS_KEY= ./gradlew help --no-daemon --no-scan --info --build-cache` | `Using remote Develocity build cache for the root build (pull-only, …` |
| CI build | `<CI_VAR>=1 DEVELOCITY_ACCESS_KEY=<server host>=dummy ./gradlew help --no-daemon --no-scan --info --build-cache` | the same line, without `pull-only` |
| Local build | `env -u <CI_VAR> DEVELOCITY_ACCESS_KEY=<server host>=dummy ./gradlew help --no-daemon --no-scan --info --build-cache` | `pull-only` |
| The cache works | `env -u <CI_VAR> -u DEVELOCITY_ACCESS_KEY ./gradlew :<project>:clean :<project>:compileJava --build-cache --no-scan --console=plain`, twice | the second run shows `> Task :<project>:compileJava FROM-CACHE` |

For the last check, pick a project with Java sources (`compileKotlin` for Kotlin). When the remote
cache cannot be reached from here, Gradle warns and logs `The remote build cache was disabled during
the build due to errors`: the local cache still answers the second run.

## Pull request

List each CI command that gained `--build-cache`, and each one left without it with the reason; or
the `org.gradle.caching=true` line, which turns the cache on for every build, local ones included.
