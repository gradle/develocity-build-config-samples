# Publishing, versioning and release notes

Builds apply the plugin with `1.+` (Gradle) or the extension with `(,2.0.0)` (Maven), so a release reaches all of them without a change on their side. So only the release pipeline publishes there, never a developer or the build pipeline: anything else published there reaches every build too. The pipelines keep the publication credentials to the default branch only where the CI provider can (`references/ci-pipelines.md`: a GitHub environment, protected GitLab variables, a separate Jenkins release job); the repository's own permissions decide who else may publish.

## Version

One place holds the version, starting at `1.0.0`:

| Project      | Where                                 |
| ------------ | ------------------------------------- |
| Gradle, both | `gradle.properties`: `version=1.0.0`  |
| Maven        | `pom.xml`: `<version>1.0.0</version>` |

Semantic versioning: a new minor or patch version must not break a build that applies it; a breaking change is a new major version, and the builds move to `2.+` or `(,3.0.0)` when they are ready.

## Release notes

`CHANGELOG.md`, newest version first, one `## <version>` heading per version:

```markdown
# Changelog

## 1.0.0

- The integration with [Develocity](<Develocity URL>)
- Common Custom User Data [plugin](https://github.com/gradle/common-custom-user-data-gradle-plugin) and/or [extension](https://github.com/gradle/common-custom-user-data-maven-extension)
- Build Scans upload in the background, except on CI.
- <the build cache line of the README's "What it configures" section>
- <one line per extra Build Scan item, e.g. Captures the team from `ACME_TEAM`, as a searchable value.>
- An optional `develocity.properties` at the root of a build adds tags, sets the Develocity project<, and turns the local or remote cache off>.
```

Keep only the Gradle plugin or Maven extension link the project has. No versions: they are in the build files.

## Publishing

### Gradle

At the end of `build.gradle`, with `id 'maven-publish'` already applied by the sample:

```groovy
publishing {
    repositories {
        maven {
            name = 'organization'
            url = '<publication repository>'
            credentials(PasswordCredentials)
        }
    }
}
```

`java-gradle-plugin` publishes both the plugin and its marker, which builds resolve the plugin ID with.

`credentials(PasswordCredentials)` reads the `organizationUsername` and `organizationPassword` Gradle properties, which the release pipeline sets from the credential variables as `ORG_GRADLE_PROJECT_organizationUsername` and `ORG_GRADLE_PROJECT_organizationPassword`. Gradle resolves them only when a task publishes to the repository, fails with the missing property names when they are not set, and keeps them out of the configuration cache: never read them with `providers.environmentVariable(...)` or `System.getenv(...)` in the build instead.

### Both

`buildSrc/src/main/kotlin/<group ID>.publishing-conventions.gradle.kts`, already applied by the three modules. Replace the sample's `repositories` block, whose unnamed repository points at `repo.myorg.com`, with this one, rather than adding a second:

```kotlin
publishing {
    repositories {
        maven {
            name = "organization"
            url = uri("<publication repository>")
            credentials(PasswordCredentials::class)
        }
    }
}
```

### Maven

In `pom.xml`, after `</build>`:

```xml
<distributionManagement>
    <repository>
        <id>organization</id>
        <url><publication repository></url>
    </repository>
</distributionManagement>
```

And `.mvn/release-settings.xml`, which only the release pipeline passes with `-s`:

```xml
<settings xmlns="http://maven.apache.org/SETTINGS/1.2.0">
    <servers>
        <server>
            <id>organization</id>
            <username>${env.<USERNAME_VAR>}</username>
            <password>${env.<PASSWORD_VAR>}</password>
        </server>
    </servers>
</settings>
```

`-s` replaces the CI agent's own `settings.xml`: when the organization has mirrors, add the same `<mirrors>` there.

## release.sh

At the root, executable. It checks the version and its notes, then publishes. The pipeline then tags the commit `v<version>` and creates the release from `release-notes.md`.

```bash
#!/usr/bin/env bash
# Publishes the version of the project, once CHANGELOG.md has its release notes.
# Run by the release pipeline, which then tags the commit v<version>.
set -euo pipefail
cd "$(dirname "$0")"

command -v git >/dev/null || { echo "git is required, to check the version is not released yet." >&2; exit 1; }

version=$(sed -n 's/^version=//p' gradle.properties)

if ! [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Version '$version' is not a release version (X.Y.Z)." >&2
  exit 1
fi
if git rev-parse -q --verify "refs/tags/v$version" >/dev/null; then
  echo "v$version is already released: bump the version and add its notes to CHANGELOG.md." >&2
  exit 1
fi
awk -v heading="## $version" '$0 == heading { found = 1; next } /^## / { found = 0 } found && (started || NF) { started = 1; print }' CHANGELOG.md > release-notes.md
if ! grep -q '[^[:space:]]' release-notes.md; then
  echo "CHANGELOG.md has no notes under '## $version'." >&2
  exit 1
fi

./gradlew build publish

echo "$version" > release-version.txt
```

For Maven, the version is read from `pom.xml` and the publish line changes: replace those two lines with

```bash
version=$(./mvnw -B -q help:evaluate -Dexpression=project.version -DforceStdout)
./mvnw -B -s .mvn/release-settings.xml deploy -Dmaven.repo.local="$PWD/.m2/repository"
```

The tag check needs the tags: the pipeline fetches them.

The pipeline tags after publishing, so a failed publish leaves no tag behind. When the tag or the release fails after a successful publish, tag the commit `v<version>` by hand (and create the release with the notes of `CHANGELOG.md`) rather than rerunning. A rerun stops at the publish only when the repository refuses redeploys of a release version: GitHub Packages does; a Nexus release repository with the deployment policy "Disable redeploy" does; Artifactory does when the publishing user has no Delete/Overwrite permission; GitLab's Package Registry accepts Maven duplicates by default, until "Allow duplicates" is turned off for Maven in the group's *Settings > Packages and registries*. Where redeploys are allowed, a rerun publishes the same version again, and builds that already resolved it keep the old one in their caches. The README's "Releasing" section says so, and the hand-over says how to block redeploys for the publication repository.

## Verify

Without publishing anything:

- `bash -n release.sh` passes.
- The notes extraction gives the `1.0.0` notes: run the `awk` line alone, with the version, and read the output. Delete the `release-notes.md` it writes.
