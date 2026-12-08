# Migrating from Gradle Enterprise

A build that already uses the Gradle Enterprise plugin or extension is migrated, not onboarded from
scratch. Map the old configuration onto the new one, keep every custom tag, value and link the build
already sets, then apply the *Modifications* on top. The official guides hold the full mapping:
[Gradle plugin](https://docs.gradle.com/develocity/legacy/gradle-plugin/legacy/#develocity_migration),
[Maven extension](https://docs.gradle.com/develocity/legacy/maven-extension/legacy/#develocity_migration).

| Tool | Before | After |
| --- | --- | --- |
| Gradle | plugin `com.gradle.enterprise` | `com.gradle.develocity` |
| Gradle | `gradleEnterprise { }` | `develocity { }` |
| Gradle | `remote(gradleEnterprise.buildCache)` | `remote(develocity.buildCache)` |
| Gradle | `com.gradle.build-scan` applied in `build.gradle` (Gradle 5) | `com.gradle.develocity` in the same root `build.gradle(.kts)`; see *Gradle version* in `gradle.md` |
| Maven | `.mvn/gradle-enterprise.xml` | `.mvn/develocity.xml` |
| Maven | root element `<gradleEnterprise>`, namespace `https://www.gradle.com/gradle-enterprise-maven` | `<develocity>`, namespace `https://www.gradle.com/develocity-maven` |
| Maven | `com.gradle:gradle-enterprise-maven-extension` in `.mvn/extensions.xml` | `com.gradle:develocity-maven-extension` |
| Maven | `<gradleEnterprise>` plugin configuration in `pom.xml` | `<develocity>`, under the new extension's coordinates |
| sbt | `addSbtPlugin("com.gradle" % "sbt-gradle-enterprise" % …)` | `sbt-develocity` |
| sbt | `gradleEnterpriseConfiguration` | `develocityConfiguration` |
| CI | `GRADLE_ENTERPRISE_ACCESS_KEY` | `DEVELOCITY_ACCESS_KEY` |

Elements renamed inside the blocks (`publishAlways()`, `termsOfServiceUrl`, `<publish>ALWAYS</publish>`)
follow the guides above. When an old element has no documented equivalent, say so in the pull
request rather than dropping it silently.

**Rename the access key in CI.** The Develocity configuration reads `DEVELOCITY_ACCESS_KEY`. Rename
every reference in the pipeline files, and say in the pull request that the repository secret has to
be created under the new name (the value keeps its format).

**A build cache the build already has is migrated as it is**, `remote(gradleEnterprise.buildCache)`,
a Maven `<buildCache>` block and an sbt build cache configuration included: onboarding does not turn
a working cache off. Map it, and leave its settings alone; this overrides *Build cache off* in the
tool's reference. A Maven or sbt build with no cache configuration had the cache on by default, so
it gets no off block either. A store gate that tested `GRADLE_ENTERPRISE_ACCESS_KEY` now tests
`DEVELOCITY_ACCESS_KEY`. The `develocity-onboarding-build-cache` skill reviews the rest.

If the mapping cannot be done with confidence (a heavily customised configuration, a build
plugin wrapping it), report what is configured and stop, as for an already-onboarded project.

The pull request says this is a migration, lists what was renamed, and says the build cache was
kept as it was.
