# Project README

Write `README.md` at the root of the project from this template. Fill every `<...>`, keep only the Gradle or Maven parts the project has (with one tool, drop its `###` heading too, and its half of `1.+ and (,2.0.0)`), and drop a section that has nothing to say. In "What it configures", keep the Common Custom User Data plugin link, the extension link, or both, as the project has them, and no versions. It is read by the people who maintain the project and by the teams whose builds apply it: plain sentences, no marketing.

````markdown
# <artifact ID>

The <Organization> Develocity convention <plugin | extension | plugin and extension>. It holds the Develocity configuration of every <Organization> build in one place: a build applies it, and gets the configuration below, instead of carrying its own copy.

## What it configures

- The integration with [Develocity](<Develocity URL>)
- Common Custom User Data [plugin](https://github.com/gradle/common-custom-user-data-gradle-plugin) and/or [extension](https://github.com/gradle/common-custom-user-data-maven-extension), which adds CI, Git and environment data to every Build Scan
- Build Scans are published for every build. They upload in the background, except on CI, where `<CI_VAR>` is set.
- The local build cache, and the remote build cache on <Develocity URL>, read by every build and written by CI builds only.<For Gradle: Gradle builds use them once they set `org.gradle.caching=true`, see below.>
- <one line per extra Build Scan item: name, source, when, searchable or not>
- Per-build adjustments in an optional `develocity.properties`, see below

## Using it

<Without anonymous Build Scans (the default):> Each build needs an access key to publish Build Scans to <Develocity URL>: on CI, set `DEVELOCITY_ACCESS_KEY` from a secret; locally, run `./gradlew provisionDevelocityAccessKey` (Gradle) or `./mvnw develocity:provision-access-key` (Maven) once.

<With anonymous Build Scans:> <Develocity URL> accepts Build Scans without an access key. A build that writes to the remote build cache, or reads it when the cache requires authentication, still needs one: on CI, set `DEVELOCITY_ACCESS_KEY` from a secret.

### Gradle

Gradle 5.0 or newer. In `settings.gradle(.kts)`, for Gradle 6.0 and newer:

```kotlin
pluginManagement {
    repositories {
        maven { url = uri("<publication repository>") }
        gradlePluginPortal()
    }
}

plugins {
    id("<plugin ID>") version "1.+"
}
```

<When the publication repository needs credentials to read, show the `credentials` block with the variables builds use. GitHub Packages always does: a token with `read:packages`, even for public packages.>

Turn the build cache on in `gradle.properties`, which the plugin cannot do itself:

```properties
org.gradle.caching=true
```

For Gradle 5, apply it in the root `build.gradle(.kts)` instead, with a static version (`1.0.0`).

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

<When the publication repository needs credentials to read, show the `settings.xml` `<server>` whose `<id>` matches the repository's, with the variables builds use. GitHub Packages always does: a token with `read:packages`.>

Remove any `develocity-maven-extension`, `gradle-enterprise-maven-extension` or `common-custom-user-data-maven-extension` from `.mvn/extensions.xml`, and `.mvn/develocity.xml`: the convention extension replaces them.

### Versions

`1.+` and `(,2.0.0)` pick up every `1.x` release without a change in the builds. Only the release pipeline publishes to <publication repository>, so a build never gets an unreleased version. A breaking change is released as `2.0.0`, and each build moves to `2.+` or `(,3.0.0)` when it is ready.

## Adjusting a build

A build can adjust the conventions with a `develocity.properties` file at its root, next to `settings.gradle(.kts)` or the top-level `pom.xml`. Every key is optional:

```properties
# Build caching, both on by default<, for Gradle once org.gradle.caching=true>
localCacheEnabled=true
remoteCacheEnabled=true

# Tags added to every Build Scan of this build, comma-separated
tags=payments,team-a

# The Develocity project of this build, for project-level access control
projectId=payments
```

The remote cache is still written by CI builds only.

## Building

JDK 17 or newer.

```bash
<build command>
```

`examples/` holds <a Gradle build | a Maven build | a Gradle and a Maven build> that apply<ies> the <plugin | extension> from the local Maven repository:

```bash
<examples command>
```

## Changing the configuration

<Where the configuration is: `ConventionDevelocityGradlePlugin` (`configureDevelocity`, `configureBuildScan`, `configureBuildCache`, `isCi`) for Gradle; `ConventionDevelocityListener` (same methods) for Maven; `DevelocityConventions` in `<artifact ID>-common` for both.> Extra Build Scan data goes in `CaptureOrganizationalMetadataAction`.

The [Develocity <Gradle plugin | Maven extension> user manual](<docs link>) lists everything that can be configured.

## Releasing

1. Set the new version in `<gradle.properties | pom.xml>`: a patch or minor version for compatible changes, a major version for breaking ones.
2. Add its notes under `## <version>` at the top of `CHANGELOG.md`.
3. Merge to `main`, then run the <Release workflow | release job | build with RELEASE checked>.

The pipeline publishes to <publication repository> with the credentials in `<USERNAME_VAR>` and `<PASSWORD_VAR>`, <CI secrets | CI/CD variables | the `organization-repository` Jenkins credential>, which it passes to the build as `<USERNAME_ENV>` and `<PASSWORD_ENV>`, then tags the commit `v<version>`<, and creates the release with its notes>. It stops when the version is already released or has no notes.

<For another CI provider: run `./release.sh` with `<USERNAME_ENV>` and `<PASSWORD_ENV>` set, then tag the commit `v$(cat release-version.txt)` and push the tag.>

## Content

- <one line per directory or file at the root: what it is>
````

Docs links: `https://docs.develocity.ai/gradle/current/gradle-plugin/` and `https://docs.develocity.ai/maven/current/maven-extension/`.
