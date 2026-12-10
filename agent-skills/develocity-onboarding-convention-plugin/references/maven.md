# Maven

The project is the `convention-develocity-maven-extension` sample: a Maven core extension, declared in `.mvn/extensions.xml` of each build, that brings the Develocity and Common Custom User Data extensions and configures them. It supports Maven 3.3.1 and newer.

## Files

Sample directory: `convention-develocity-maven-extension`.

| From the sample     | To the project    |
| ------------------- | ----------------- |
| `extension/`        | the root          |
| `examples/maven_3/` | `examples/maven/` |

Write a `.gitignore`:

```
target/
dependency-reduced-pom.xml
**/.mvn/.develocity/
.idea/
.m2/
release-notes.md
release-version.txt
```

## Names

- `pom.xml`: `<groupId><group ID></groupId>`, `<artifactId><artifact ID></artifactId>`, `<name><Organization> Develocity convention extension</name>`, `<description>Applies and configures the Develocity Maven extension for <Organization></description>`. Keep `<version>1.0.0</version>`.

- `pom.xml`: replace `maven.compiler.source` and `maven.compiler.target` with `<maven.compiler.release>8</maven.compiler.release>`, and the `<source>1.8</source>` and `<target>1.8</target>` of the compiler plugin with `<release>8</release>`: the JDK 17 that builds the project then checks the Java 8 API too.
- `pom.xml`: remove the `release` profile. It signs with a GPG key and uses the Maven Release Plugin, which pushes commits and tags: `references/release.md` replaces both.
- `src/main/resources/META-INF/plexus/components.xml`: `<implementation><package>.ConventionDevelocityListener</implementation>` and `<description>Configures the Develocity Maven extension for <Organization></description>`.
- Java sources: move `src/main/java/com/myorg/` to `src/main/java/<package as a path>/`, and set `package <package>;` in each file.
- Repository mirrors: Maven reads them from the developer's and CI's `settings.xml`, not from the project: nothing to change in `pom.xml`. The README says so. The Maven wrapper does not read `settings.xml`: with a mirror of Maven Central, point `distributionUrl` in `.mvn/wrapper/maven-wrapper.properties` (also in `examples/maven/`) at it, replacing `https://repo.maven.apache.org/maven2`, and say in the README's "Building" section that `MVNW_REPOURL` does the same per machine. Without a mirror, keep it.

## Configuration

In `ConventionDevelocityListener.java`:

- `develocity.setServer("<Develocity URL>");`
- `isCi()`: `return System.getenv().containsKey("<CI_VAR>");`. With several variables, `||` them.

- `configureBuildCache`: as `references/build-cache.md` says for the build cache input. With the cache off, set both caches off explicitly: the extension turns the local cache and remote reads on by default.

Keep the rest: Build Scans upload in the background except on CI. When the user asked for another behavior, change it here and say so.

## Example build

`examples/maven/` shows how a build applies the extension, and the pipelines and the verification use it.

- `.mvn/extensions.xml`: `<groupId><group ID></groupId>`, `<artifactId><artifact ID></artifactId>`, `<version>(,2.0.0)</version>`.
- `pom.xml`: `<groupId><group ID>.example</groupId>`, `<artifactId>example-build</artifactId>`, `<name><Organization> Develocity convention extension example</name>`.
- Add `src/main/java/example/Example.java` (`package example; public class Example {}`), so the build compiles something the cache can store, and `<maven.compiler.release>8</maven.compiler.release>` to the `pom.xml` properties.

## Verify

```bash
./mvnw -B install -Dmaven.repo.local=<scratch dir>/m2
cd examples/maven
env -u <CI_VAR> <item variables> ./mvnw -B clean verify -Dmaven.repo.local=<scratch dir>/m2 -Ddevelocity.cache.local.enabled=false -Ddevelocity.cache.remote.enabled=false <item system properties>
<CI_VAR>=true <item variables> ./mvnw -B clean verify -Dmaven.repo.local=<scratch dir>/m2 -Ddevelocity.cache.local.enabled=false -Ddevelocity.cache.remote.enabled=false <item system properties>
```

Expect the Build Scan lines of SKILL.md step 7 in both runs, then run the checks of `references/build-cache.md`.
