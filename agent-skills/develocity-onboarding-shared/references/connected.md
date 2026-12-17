# The project is connected to Develocity

Look for the Develocity configuration, and read the server URL from it:

| Tool | Develocity | Gradle Enterprise only |
| --- | --- | --- |
| Gradle | the `com.gradle.develocity` plugin and its `develocity {}` block, in `settings.gradle(.kts)` (Gradle 6+) or the root `build.gradle(.kts)` (Gradle 5) | `com.gradle.enterprise` |
| Maven | `develocity-maven-extension` in `.mvn/extensions.xml`, with `.mvn/develocity.xml` | `gradle-enterprise-maven-extension` |
| sbt | the `sbt-develocity` plugin in `project/plugins.sbt` | `sbt-gradle-enterprise` |
| npm | `@gradle-tech/develocity-agent` | none |
| Bazel | `--bes_backend` pointing to the server in `.bazelrc` | none |

- Nothing found: stop, and point the user to the `develocity-onboarding` skill.
- Gradle Enterprise only: stop. Migrate first; the `develocity-onboarding` skill does it.

A skill that supports fewer tools says so, and stops on the others.
