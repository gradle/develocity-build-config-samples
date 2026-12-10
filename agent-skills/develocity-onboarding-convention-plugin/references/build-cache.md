# Build cache

The build cache input decides what the plugin or extension does with the Develocity build cache:

| Build cache          | Local cache  | Remote cache                                                | Builds need                                                          |
| -------------------- | ------------ | ----------------------------------------------------------- | -------------------------------------------------------------------- |
| off (the default)    | Gradle: left to the build; Maven: off | off                                                         | nothing                                                              |
| CI only              | on CI only   | read on CI; written on CI with an access key               | Gradle: `--build-cache` on the CI commands; Maven: `clean` on them   |
| CI and local builds  | on           | read by every build; written on CI with an access key      | Gradle: `org.gradle.caching=true`; Maven: `clean` on the CI commands |

Off is what a build gets from the Develocity onboarding: Build Scans only. A Gradle build keeps whatever cache it sets up itself, and gets no Develocity remote cache from the plugin. The Maven extension, which turns its caches on by default, gets both turned off. Every build of the organization takes the cache at once when the plugin turns it on, so a team starts with CI only and opens it to local builds once CI fills the remote cache.

A CI build writes to the remote cache only when `DEVELOCITY_ACCESS_KEY` is set and not empty: a fork's build, or a CI job without the secret, reads only instead of logging a refused store on every build. The key CI provides must belong to a user with the "Read and write Build Cache data" permission, or every store is refused and the remote cache stays empty; the checks below use a dummy key and cannot catch that. CI provides it as the `DEVELOCITY_ACCESS_KEY` environment variable: `hasAccessKey()` reads only that, not `keys.properties` or `gradle.properties`.

## Code

Off:

- Gradle: remove `configureBuildCache` and its call: the plugin leaves the build cache to the build.
- Maven: in `configureBuildCache`, set the local and the remote cache `enabled` to `false`, and nothing else.
- Both: remove `configureBuildCache` and its call from `DevelocityConventions`. In the Gradle plugin's `configureGradle6OrNewer`, create the adapter as `configureGradle5` does, with `new GradleDevelocityConfigurable(develocity)`: the two-argument constructor registers a Develocity remote cache, which a build that declares its own `remote(develocity.buildCache)` would then reuse. In the Maven listener, after `configureDevelocity`, turn the extension's two caches off: `develocity.getBuildCache().getLocal().setEnabled(false);` and `develocity.getBuildCache().getRemote().setEnabled(false);`.

With a cache, in `configureBuildCache`, with `ci` = `isCi()` and `accessKey` = `DEVELOCITY_ACCESS_KEY` is set and not empty:

| Build cache         | Local `enabled` | Local `store` | Remote `enabled` | Remote `store`     |
| ------------------- | --------------- | ------------- | ---------------- | ------------------ |
| CI only             | `ci`            | `true`        | `ci`             | `ci && accessKey`  |
| CI and local builds | `true`          | `true`        | `true`           | `ci && accessKey`  |

With CI only, a local build uses no cache at all, Maven included, even when it sets `org.gradle.caching=true` or passes `--build-cache`.

The store setter is `setPush` (Gradle), `setStoreEnabled` (Maven, both). Read the key the way the project reads `<CI_VAR>`:

| Project | `accessKey`                                                                                   |
| ------- | --------------------------------------------------------------------------------------------- |
| Gradle  | `environmentVariable("DEVELOCITY_ACCESS_KEY").filter(key -> !key.trim().isEmpty()).isPresent()` |
| Maven   | `System.getenv("DEVELOCITY_ACCESS_KEY") != null && !System.getenv("DEVELOCITY_ACCESS_KEY").trim().isEmpty()` |
| Both    | `context.environmentVariable("DEVELOCITY_ACCESS_KEY").filter(key -> !key.trim().isEmpty()).isPresent()` |

Keep it in a private `hasAccessKey()` method next to `isCi()`. With a cache, `develocity.properties` can still turn either cache off (`references/develocity-properties.md`): `enabled` is the value above and the file's key. With the cache off, leave the cache keys out of the class and the file.

On Gradle 5, the plugin cannot configure the build cache: say so when the cache is on.

## What builds must do

These go in the README's "Using it" section, and in the hand-over:

- Gradle, CI only: add `--build-cache` to the CI commands that build. `org.gradle.caching=true` is not needed: the plugin keeps the caches off for local builds either way.
- Gradle, CI and local builds: `org.gradle.caching=true` in `gradle.properties`.
- Maven, with a cache: the extension only stores when the invocation includes `clean`. Add it to the CI commands that build (`./mvnw -B verify` becomes `./mvnw -B clean verify`), except one that reuses an earlier step's output, such as a `deploy` after a separate `package`.
- A build takes one remote cache. One that already uses another remote cache (Gradle's `HttpBuildCache`, Apache's `maven-build-cache-extension`) chooses before applying the plugin: drop it, or turn the Develocity cache off in its `develocity.properties`.
- A build that turned its cache off on purpose (`org.gradle.caching=false`, `--no-build-cache`, `develocity.cache.*.enabled=false`) keeps it off: the plugin never overrides those.
- Release, publish and deploy commands use the cache like any other command. When a release must not take cached outputs, pass `--no-build-cache` (Gradle) or `-Ddevelocity.cache.local.enabled=false -Ddevelocity.cache.remote.enabled=false` (Maven).

## Verify

Read the configuration the build resolved, not the store warnings: those depend on whether the developer may write to the cache. Run from the example build, after the Build Scan runs of SKILL.md step 7, without a Build Scan and with a dummy key so that no real key is used: `DEVELOCITY_ACCESS_KEY=<server host>=dummy`. Never use a real key here. Every command takes `-Dmaven.repo.local=<scratch dir>/m2`, as everywhere in step 7: Gradle's `mavenLocal()` reads it too, and the plugin is only there. A check counts only when the build ends with `BUILD SUCCESSFUL` (Gradle) or `BUILD SUCCESS` (Maven): a missing line in a failed build proves nothing.

Gradle, with `--build-cache` on every command (it stands for `org.gradle.caching=true`, or the CI command):

| Way                   | Command                                                                                                         |
| --------------------- | --------------------------------------------------------------------------------------------------------------- |
| Local                 | `env -u <CI_VAR> DEVELOCITY_ACCESS_KEY=<server host>=dummy ./gradlew help --no-daemon --no-scan --info --build-cache -Dmaven.repo.local=<scratch dir>/m2` |
| CI without a key      | `<CI_VAR>=true DEVELOCITY_ACCESS_KEY= ./gradlew help --no-daemon --no-scan --info --build-cache -Dmaven.repo.local=<scratch dir>/m2`                |
| CI                    | `<CI_VAR>=true DEVELOCITY_ACCESS_KEY=<server host>=dummy ./gradlew help --no-daemon --no-scan --info --build-cache -Dmaven.repo.local=<scratch dir>/m2` |

| Build cache         | Local                                                   | CI without a key | CI                                    |
| ------------------- | ------------------------------------------------------- | ---------------- | ------------------------------------- |
| off                 | no `Using remote Develocity build cache` line           | the same         | the same                              |
| CI only             | no `Using remote Develocity build cache` line           | `pull-only`      | the line without `pull-only`          |
| CI and local builds | `Using remote Develocity build cache … (pull-only, …)` | `pull-only`      | the line without `pull-only`          |

Maven, with `-X`, where the extension prints its configuration after `Using the build cache with the following configuration:`, with `storeEnabled` under `Remote build cache` when the server answers:

| Way              | Command                                                                                           |
| ---------------- | ------------------------------------------------------------------------------------------------- |
| Local            | `env -u <CI_VAR> DEVELOCITY_ACCESS_KEY=<server host>=dummy ./mvnw -B -X clean validate -Ddevelocity.scan.disabled=true -Dmaven.repo.local=<scratch dir>/m2` |
| CI without a key | `<CI_VAR>=true DEVELOCITY_ACCESS_KEY= ./mvnw -B -X clean validate -Ddevelocity.scan.disabled=true -Dmaven.repo.local=<scratch dir>/m2` |
| CI               | `<CI_VAR>=true DEVELOCITY_ACCESS_KEY=<server host>=dummy ./mvnw -B -X clean validate -Ddevelocity.scan.disabled=true -Dmaven.repo.local=<scratch dir>/m2` |

| Build cache         | Local                                  | CI without a key       | CI                    |
| ------------------- | -------------------------------------- | ---------------------- | --------------------- |
| off                 | `Not using the build cache`            | the same               | the same              |
| CI only             | `Not using the build cache`            | `storeEnabled: false`  | `storeEnabled: true`  |
| CI and local builds | `storeEnabled: false`                  | `storeEnabled: false`  | `storeEnabled: true`  |

`Not using the build cache` is followed by `Neither the local or remote build cache were enabled in the configuration of the build.` Maven prints `Remote build cache: disabled` instead of `storeEnabled` when it could not contact Develocity: when a check expected to show `storeEnabled` shows `Remote build cache: disabled` instead, report that check as not observed, never as passed.

Then the cache hit, with `DEVELOCITY_ACCESS_KEY` unset so that nothing is written to the remote cache. `env` takes its `-u` options before the assignments. With a cache, twice each:

| Build cache         | Command                                                                                                  |
| ------------------- | -------------------------------------------------------------------------------------------------------- |
| CI only             | `env -u DEVELOCITY_ACCESS_KEY <CI_VAR>=true ./gradlew clean compileJava --build-cache --no-scan --console=plain -Dmaven.repo.local=<scratch dir>/m2` |
| CI and local builds | `env -u DEVELOCITY_ACCESS_KEY -u <CI_VAR> ./gradlew clean compileJava --build-cache --no-scan --console=plain -Dmaven.repo.local=<scratch dir>/m2` |

The second run shows `> Task :compileJava FROM-CACHE`. Maven, the same way with `./mvnw -B clean compile -Ddevelocity.scan.disabled=true -Dmaven.repo.local=<scratch dir>/m2`: the second run logs `Loaded from the build cache`.

With the cache off, run the Maven one, `env -u DEVELOCITY_ACCESS_KEY -u <CI_VAR> ./mvnw -B clean compile -Ddevelocity.scan.disabled=true -Dmaven.repo.local=<scratch dir>/m2`, twice: the second run does not log `Loaded from the build cache`, which proves the extension's cache is off. Gradle's local cache is the build's own then: nothing to check.
