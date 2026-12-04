# Maven: `.mvn/develocity.xml`, the CI commands

## Connected

`com.gradle:develocity-maven-extension` in `.mvn/extensions.xml`, and `.mvn/develocity.xml`.

## Current state

Look in `.mvn/develocity.xml`, `.mvn/extensions.xml`, `.mvn/maven.config`, the POMs, the CI
commands and the scripts they call:

| Found | Means |
| --- | --- |
| `<buildCache>` with local and remote `<enabled>false</enabled>` | what `develocity-onboarding` writes: the normal case |
| No `<buildCache>` | the extension's defaults: local cache on, remote read on, nothing stored remotely. Also normal |
| A remote `<storeEnabled>` | the Develocity cache is already configured: review it |
| `org.apache.maven.extensions:maven-build-cache-extension` | another build cache: step 2 |
| `-Ddevelocity.cache.local.enabled=false` or `-Ddevelocity.cache.remote.enabled=false` in a CI command or `.mvn/maven.config` | turned off on purpose, maybe: step 2 |
| `<storeEnabled>false</storeEnabled>` on a goal's `outputs` in a POM | a goal kept out of the cache on purpose: leave it |

## Configuration

```xml
<buildCache>
  <local>
    <enabled>true</enabled>
  </local>
  <remote>
    <enabled>true</enabled>
    <storeEnabled>#{env['<CI_VAR>'] != null and env['DEVELOCITY_ACCESS_KEY'] != null and env['DEVELOCITY_ACCESS_KEY'] != ''}</storeEnabled>
  </remote>
</buildCache>
```

With several CI providers, `env['<CI_VAR>'] != null` becomes `(env['A'] != null or env['B'] != null)`.

The samples' `isTrue(...)` / `isFalse(...)` helpers read the *value* of a variable; presence is what
is wanted, so use the comparisons above.

With Develocity Edge, add `<edgeDiscovery>true</edgeDiscovery>` to the top-level `<server>`
(extension 1.23 or later). A build that already uses a Build Cache Node keeps its URL in `<remote>`:

```xml
<server>
  <url>https://<node host>/cache/</url>
</server>
```

## Merging

Replace the `<buildCache>` block `develocity-onboarding` wrote; otherwise add the block after
`<buildScan>`. Leave every other element alone.

## `clean` in CI

The extension only stores to the build cache when the `clean` lifecycle is part of the invocation;
otherwise it logs "This build will only read from the build cache". If the CI command runs `verify`
or `install` without `clean`, the store gate above never takes effect and CI never fills the remote
cache. So add `clean` to the Maven commands in CI that build (`./mvnw -B verify` becomes
`./mvnw -B clean verify`).

Skip a command that reuses the output of an earlier step in the same job, such as a `deploy` or
`site` run after a separate `package` step: `clean` would delete what it needs. Name it in the pull
request instead.

## Checks

| Check | Command | Expect |
| --- | --- | --- |
| Loads | `./mvnw -B -ntp validate` | succeeds |
| Fork-like CI build | `<CI_VAR>=1 DEVELOCITY_ACCESS_KEY= ./mvnw -B -ntp -X clean validate` | `storeEnabled: false` under `Remote build cache` |
| The cache works | `env -u <CI_VAR> -u DEVELOCITY_ACCESS_KEY ./mvnw -B -ntp clean compile`, twice | the second run logs `Loaded from the build cache, saving …` |

Maven only prints the remote cache's configuration when the server answers; otherwise it logs
`Remote build cache: disabled`, and the pull request says the gate was not observed. The positive
side of the gate, a CI build with a key, is seen on CI (`references/verification.md`). On a large
build, run the last check on one module: `-pl <module> -am`.

## Pull request

List each CI command that gained `clean`, and each one skipped with the reason.
