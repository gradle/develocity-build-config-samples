# Project README

Write `README.md` at the root of the project from this template. Fill every `<...>`, keep only the Gradle or Maven parts the project has (with one tool, drop its `###` heading too, and its half of `1.+ and (,2.0.0)`), and drop a section that has nothing to say. In "What it configures", keep the Common Custom User Data plugin link, the extension link, or both, as the project has them, and no versions. It is read by the people who maintain the project and by the teams whose builds apply it: plain sentences, no marketing. Keep the `<Build cache off:>`, `<CI only:>`, `<CI and local builds:>` and `<With a build cache:>` parts that match the build cache input, without the marker, and the `<GitHub Actions:>`, `<GitLab CI:>` or `<Jenkins:>` part of the CI provider (none for another provider): a `<With a build cache:>` on a line of its own covers the paragraphs up to the next heading, and inside the `develocity.properties` block only the lines up to the next blank line. Keep the read-credentials parts for GitHub Packages, or when the user said reading the publication repository needs credentials; when nobody said, keep them, introduced with "When <publication repository> needs credentials to read". `<READ_USERNAME_VAR>` and `<READ_PASSWORD_VAR>` are the variables builds read the publication repository with: the credential variables, unless the user named others.

````markdown
# <artifact ID>

The <Organization> Develocity convention <plugin | extension | plugin and extension>. It holds the Develocity configuration of every <Organization> build in one place: a build applies it, and gets the configuration below, instead of carrying its own copy.

## What it configures

- The integration with [Develocity](<Develocity URL>)
- Common Custom User Data [plugin](https://github.com/gradle/common-custom-user-data-gradle-plugin) and/or [extension](https://github.com/gradle/common-custom-user-data-maven-extension), which adds CI, Git and environment data to every Build Scan
- Build Scans are published for every build. They upload in the background, except on CI, where `<CI_VAR>` is set.
- <Build cache off:> No build cache: builds publish Build Scans only.<For Gradle: A Gradle build keeps the cache it sets up itself.>
- <CI only:> The local build cache, and the remote build cache on <Develocity URL>, on CI builds only. CI builds write to the remote cache when `DEVELOCITY_ACCESS_KEY` is set.
- <CI and local builds:> The local build cache, and the remote build cache on <Develocity URL>, read by every build. CI builds write to the remote cache when `DEVELOCITY_ACCESS_KEY` is set.
- <one line per extra Build Scan item: name, source, when, searchable or not>
- Per-build adjustments in an optional `develocity.properties`, see below

## Using it

<Without anonymous Build Scans (the default):> Each build needs an access key to publish Build Scans to <Develocity URL>: on CI, set `DEVELOCITY_ACCESS_KEY` from a secret; locally, run `./gradlew provisionDevelocityAccessKey` (Gradle) or `./mvnw develocity:provision-access-key` (Maven) once.

<With anonymous Build Scans:> <Develocity URL> accepts Build Scans without an access key. <With a build cache:> A build that writes to the remote build cache, or reads it when the cache requires authentication, still needs one: on CI, set `DEVELOCITY_ACCESS_KEY` from a secret.

<With a build cache:> The CI key's user needs the "Read and write Build Cache data" permission, or the remote cache stays empty. CI provides it as the `DEVELOCITY_ACCESS_KEY` environment variable: CI builds write to the remote cache only when that variable is set, whatever `keys.properties` holds.

### Gradle

Gradle 5.0 or newer. In `settings.gradle(.kts)`, for Gradle 6.9 and newer:

```kotlin
pluginManagement {
    repositories {
        exclusiveContent {
            forRepository {
                maven { url = uri("<publication repository>") }
            }
            filter {
                includeModule("<group ID>", "<Gradle artifact ID>")
                includeGroup("<plugin ID>")
            }
        }
        gradlePluginPortal()
    }
}

plugins {
    id("<plugin ID>") version "1.+"
}
```

<With a Plugin Portal mirror, write `maven { url = uri("<Plugin Portal mirror>") }` instead of `gradlePluginPortal()`, here and below.>

`exclusiveContent` takes the plugin and its marker (whose group is the plugin ID) from <publication repository> only, and nothing else from it: the organization's other artifacts keep resolving from where they are. `<Gradle artifact ID>` is `<artifact ID>` (Gradle), or `<artifact ID>-gradle-plugin` with a second `includeModule` for `<artifact ID>-common` (both).

<When the publication repository needs credentials to read, write the `maven { }` block out with them, e.g.:>

```kotlin
maven {
    url = uri("<publication repository>")
    credentials {
        username = System.getenv("<READ_USERNAME_VAR>")
        password = System.getenv("<READ_PASSWORD_VAR>")
    }
}
```

<With the variables the organization's builds use to read. GitHub Packages always needs them: a token with `read:packages`, even for public packages.>

For Gradle 6.2 to 6.8, use a static version (`1.0.0`) instead of `1.+`: dynamic plugin versions need 6.9.

For Gradle 5.0 to 6.1, which have no `exclusiveContent`, list the repository plainly, with a static version:

```kotlin
pluginManagement {
    repositories {
        maven {
            url = uri("<publication repository>")
            credentials {
                username = System.getenv("<READ_USERNAME_VAR>")
                password = System.getenv("<READ_PASSWORD_VAR>")
            }
        }
        gradlePluginPortal()
    }
}
```

<Keep `credentials { }` only when the publication repository needs credentials to read.> On Gradle 6.0 and 6.1, apply the plugin in the same file's `plugins { }`; on Gradle 5, in the root `build.gradle(.kts)`: `plugins { id("<plugin ID>") version "1.0.0" }`.

<CI only:> Turn the build cache on in the CI commands that build, with `--build-cache`, e.g. `./gradlew build --build-cache`. `org.gradle.caching=true` is not needed: the plugin keeps the caches off for local builds.

<CI and local builds:> Turn the build cache on in `gradle.properties`, which the plugin cannot do itself:

```properties
org.gradle.caching=true
```

Remove any Develocity, Gradle Enterprise or Common Custom User Data plugin and `develocity { }` block the build applies itself: the convention plugin replaces them.

### Maven

Maven 3.3.1 or newer. In `.mvn/extensions.xml`:

```xml
<extensions>
    <extension>
        <groupId><group ID></groupId>
        <artifactId><Maven artifact ID></artifactId>
        <version>(,2.0.0)</version>
    </extension>
</extensions>
```

Maven resolves core extensions from the plugin repositories: <publication repository> must be one, in `settings.xml` or through the organization's mirror.

<When the publication repository needs credentials to read, write out the `settings.xml` `<server>`, e.g.:>

```xml
<servers>
    <server>
        <id>organization</id>
        <username>${env.<READ_USERNAME_VAR>}</username>
        <password>${env.<READ_PASSWORD_VAR>}</password>
    </server>
</servers>
```

<The `<id>` is the one the build's `settings.xml` gives the repository or mirror that serves the extension: say so. With the variables the organization's builds use to read. GitHub Packages always needs them: a token with `read:packages`.>

<With a build cache:> The extension only writes to the build cache when the command includes `clean`: add it to the CI commands that build (`./mvnw -B clean verify`), except one that reuses an earlier step's output, such as a `deploy` after a separate `package`.

Remove any `develocity-maven-extension`, `gradle-enterprise-maven-extension` or `common-custom-user-data-maven-extension` from `.mvn/extensions.xml`, and `.mvn/develocity.xml`: the convention extension replaces them.

### Versions

`1.+` and `(,2.0.0)` pick up every `1.x` release without a change in the builds. Only the release pipeline should publish to <publication repository>: anything else published there reaches every build. <GitHub Actions:> The publication credentials are secrets of the `release` environment, whose deployment branches are limited to `main`, so that a workflow pushed on another branch cannot read them.<With GitHub Packages: Any workflow of this repository can still publish to GitHub Packages, with `packages: write`: branch protection and reviews on workflow changes are what limit it.> <GitLab CI:> The publication credentials are protected CI/CD variables, so only the pipelines of protected branches, `main` alone, get them. <Jenkins:> The release runs from a Pipeline job that builds `main` only, in a folder of its own that holds the credentials: a Multibranch Pipeline would let every branch's Jenkinsfile use them. A breaking change is released as `2.0.0`, and each build moves to `2.+` or `(,3.0.0)` when it is ready.

A release reaches the builds as they next resolve the version: Gradle checks a dynamic version again after 24 hours, or at once with `--refresh-dependencies`; Maven with `-U`, or as its update policy says. To try a release on one build first, pin it there (`version "1.3.0"`, `<version>1.3.0</version>`). When a release breaks builds, do not delete it: release a fix as the next version (roll forward), and in the meantime pin the affected builds to the last good version.

<With a build cache:>
Releasing a version that turns the build cache on, or opens it to local builds, changes every build at once: start with CI only, and open it to local builds once CI fills the remote cache.

A build that already uses another remote cache (Gradle's `HttpBuildCache`, Apache's `maven-build-cache-extension`) chooses before applying the <plugin | extension>: drop it, or turn the Develocity cache off in its `develocity.properties`. A build that turned its cache off itself (`org.gradle.caching=false`, `--no-build-cache`, `develocity.cache.*.enabled=false`) keeps it off. When a release must not take cached outputs, pass `--no-build-cache` (Gradle) or `-Ddevelocity.cache.local.enabled=false -Ddevelocity.cache.remote.enabled=false` (Maven).

## Adjusting a build

A build can adjust the conventions with a `develocity.properties` file at its root, next to `settings.gradle(.kts)` or the top-level `pom.xml`. Every key is optional:

```properties
<With a build cache:>
# Build caching, both on by default where the conventions turn the cache on
localCacheEnabled=true
remoteCacheEnabled=true

# Tags added to every Build Scan of this build, comma-separated
tags=payments,team-a

# The Develocity project of this build, for project-level access control
projectId=payments
```

<With a build cache:> `true` never turns on a cache the conventions keep off, and the remote cache is still written by CI builds with an access key only.

<For Gradle: An invalid value fails a Gradle build, naming the key: a `projectId` with whitespace or over 256 characters<With a build cache: , or a cache key other than `true` or `false`>. So does a file that cannot be read, e.g. with a malformed `\uXXXX` escape, naming the file.><For Maven: An invalid value makes a Maven build log a warning naming the key, and the build goes on with the key's default (<With a build cache: `true` for a cache key, >no project for `projectId`). When the file cannot be read, e.g. with a malformed `\uXXXX` escape, the warning names the file and the build ignores the whole file: its Build Scans go out without the `projectId` and the `tags`. Check the log after editing the file.>

## Building

JDK 17 or newer.<For Gradle: The Gradle wrapper downloads Gradle from services.gradle.org<, or the organization's copy>, and the build downloads a JDK 8 for its toolchain from the vendor when the machine has none.> <For Maven: The Maven wrapper downloads Maven from Maven Central<, or the organization's mirror>; `MVNW_REPOURL` points it at another repository on one machine.>

```bash
<build command>
```

`examples/` holds <a Gradle build | a Maven build | a Gradle and a Maven build> that apply<ies> the <plugin | extension> from the workspace's `.m2/repository`, where the build command installs it, so the unreleased version never reaches `~/.m2/repository`:

```bash
<examples command>
```

## Changing the configuration

<Where the configuration is: `ConventionDevelocityGradlePlugin` (`configureDevelocity`, `configureBuildScan`, `configureBuildCache`, `isCi`) for Gradle; `ConventionDevelocityListener` (same methods) for Maven; `DevelocityConventions` in `<artifact ID>-common` for both.> Extra Build Scan data goes in `CaptureOrganizationalMetadataAction`.

To add a setting, e.g. Predictive Test Selection: <One tool:> add a `configure<Feature>` method next to `configureBuildScan`, called from `configureDevelocity`. <Both:> add it to `DevelocityConventions`; when the `configurable/` interfaces do not have it yet, add the method to the interface, then implement it in the Gradle plugin's and the Maven extension's adapters. Let a build opt in with a `develocity.properties` key, off by default, and release it as a minor version: with `1.+` and `(,2.0.0)`, a release reaches every build at once.

The [Develocity <Gradle plugin | Maven extension> user manual](<docs link>) lists everything that can be configured.

## Releasing

1. Set the new version in `<gradle.properties | pom.xml>`: a patch or minor version for compatible changes, a major version for breaking ones.
2. Add its notes under `## <version>` at the top of `CHANGELOG.md`.
3. Merge to `main`, then run the <Release workflow | release job | build with RELEASE checked>.

The pipeline publishes to <publication repository> with the credentials in <`<USERNAME_VAR>` and `<PASSWORD_VAR>`, secrets of the `release` environment | `<USERNAME_VAR>` and `<PASSWORD_VAR>`, protected CI/CD variables | the Jenkins "Username with password" credential with the ID `organization-repository`>, which it passes to the build as `<USERNAME_ENV>` and `<PASSWORD_ENV>`, then tags the commit `v<version>`<, and creates the release with its notes><For Jenkins: , pushing the tag with the `organization-git` credential>. It stops when the version is already released or has no notes. When the publish succeeded but the tag< or the release> failed, tag the commit `v<version>` by hand<, and create the release with its notes>, rather than rerunning: a rerun stops at the publish only when <publication repository> refuses redeploys of a release version; where it allows them, the rerun publishes the same version again, and builds that already resolved it keep the old one. <How redeploys are blocked for this repository, from `references/release.md`.>

<For another CI provider: run `./release.sh` with `<USERNAME_ENV>` and `<PASSWORD_ENV>` set, then tag the commit `v$(cat release-version.txt)` and push the tag.>

## Content

- <one line per directory or file at the root: what it is>
````

Docs links: `https://docs.develocity.ai/gradle/current/gradle-plugin/` and `https://docs.develocity.ai/maven/current/maven-extension/`.
