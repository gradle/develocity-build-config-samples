# Maven

The project is the `convention-develocity-maven-extension` sample: a Maven core extension, declared in `.mvn/extensions.xml` of each build, that brings the Develocity and Common Custom User Data extensions and configures them. It supports Maven 3.3.1 and newer.

## Files

Sample directory: `convention-develocity-maven-extension`.

| From the sample      | To the project    |
| -------------------- | ----------------- |
| `extension/`         | the root          |
| `examples/maven_3/`  | `examples/maven/` |

Write a `.gitignore`:

```
target/
dependency-reduced-pom.xml
**/.mvn/.develocity/
.idea/
release-notes.md
release-version.txt
```

## Names

- `pom.xml`: `<groupId><group ID></groupId>`, `<artifactId><artifact ID></artifactId>`, `<name><Organization> Develocity convention extension</name>`, `<description>Applies and configures the Develocity Maven extension for <Organization></description>`. Keep `<version>1.0.0</version>`.

- `pom.xml`: remove the `release` profile. It signs with a GPG key and uses the Maven Release Plugin, which pushes commits and tags: `references/release.md` replaces both.
- `src/main/resources/META-INF/plexus/components.xml`: `<implementation><package>.ConventionDevelocityListener</implementation>` and `<description>Configures the Develocity Maven extension for <Organization></description>`.
- Java sources: move `src/main/java/com/myorg/` to `src/main/java/<package as a path>/`, and set `package <package>;` in each file.
- Repository mirrors: Maven reads them from the developer's and CI's `settings.xml`, not from the project: nothing to change. The README says so.

## Configuration

In `ConventionDevelocityListener.java`:

- `develocity.setServer("<Develocity URL>");`
- `isCi()`: `return System.getenv().containsKey("<CI_VAR>");`. With several variables, `||` them.

Keep the rest: Build Scans upload in the background except on CI, and the remote build cache is read everywhere and written on CI only. When the user asked for another behavior, change it here and say so.

## Example build

`examples/maven/` shows how a build applies the extension, and the pipelines and the verification use it.

- `.mvn/extensions.xml`: `<groupId><group ID></groupId>`, `<artifactId><artifact ID></artifactId>`, `<version>(,2.0.0)</version>`.
- `pom.xml`: `<groupId><group ID>.example</groupId>`, `<artifactId>example-build</artifactId>`, `<name><Organization> Develocity convention extension example</name>`.
- Add `src/main/java/example/Example.java` (`package example; public class Example {}`), so the build compiles something the cache can store.

## Verify

```bash
./mvnw -B install -Dmaven.repo.local=<scratch dir>/m2
cd examples/maven
env -u <CI_VAR> <item variables> ./mvnw -B clean verify -Dmaven.repo.local=<scratch dir>/m2 <item system properties>
<CI_VAR>=true <item variables> ./mvnw -B clean verify -Dmaven.repo.local=<scratch dir>/m2 -Ddevelocity.cache.local.enabled=false <item system properties>
```

The local run goes first, and the CI run turns the local build cache off: a goal taken from the local cache is never stored remotely, so the store attempt would not show. Expect the Build Scan lines of SKILL.md step 7 in both runs, and on the CI run only `[WARNING] Could not store entry ... in remote build cache: Storing entry at '<Develocity URL>/cache/...'`. When the developer may write to the cache, the store succeeds without a warning: check the remote cache stores in the CI run's Build Scan instead.
