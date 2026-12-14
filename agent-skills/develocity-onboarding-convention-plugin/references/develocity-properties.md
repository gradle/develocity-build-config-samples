# develocity.properties

A build that applies the convention plugin or extension can adjust it with an optional `develocity.properties` file at its root, next to `settings.gradle(.kts)` or the top-level `pom.xml`. Without the file, the conventions apply as they are.

```properties
# Build caching, both on by default where the conventions turn the cache on
localCacheEnabled=true
remoteCacheEnabled=true

# Tags added to every Build Scan of this build, comma-separated
tags=payments,team-a

# The Develocity project of this build, for project-level access control
projectId=payments
```

With the build cache off (`references/build-cache.md`), leave the two cache keys out: of the file, the class, the README and the CHANGELOG. With a cache, the conventions' rules stay: `true` never turns on a cache the conventions keep off (local builds with CI only), and the remote cache is written on CI with an access key only. On Gradle 5, the plugin cannot configure the build cache, so the two cache keys have no effect there.

A value other than `true` or `false` fails a Gradle build with the key's name, so that a typo never turns a cache off silently, and so do a `projectId` with whitespace or over 256 characters, which the plugin and the extension refuse, and a file `Properties` cannot read, e.g. a malformed `\uXXXX` escape. The Maven listener must never throw: the extension catches the exception, logs `Error executing a DevelocityListener callback`, and the build goes on without any of the conventions, server and cache rules included, so that a local cache the conventions keep off comes back on. The Maven listener loads the file with a warning callback instead: the build logs a warning naming the key, or the file, and keeps the conventions with that key's default (no project for `projectId`), or every key's default when the file cannot be read: the warning says that `projectId` and `tags` are dropped, and the Build Scans go out without them. Say so in the README's "Adjusting a build" section.

## The class

`DevelocityProperties.java`, next to the other sources (Gradle, Maven), or in the common module (both). Java 8:

```java
package <package>;

import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Properties;
import java.util.function.Consumer;

/**
 * The optional develocity.properties file at the root of a build, which adjusts the conventions for that build.
 */
public final class DevelocityProperties {

    public static final String FILE_NAME = "develocity.properties";

    private final boolean localCacheEnabled;
    private final boolean remoteCacheEnabled;
    private final List<String> tags;
    private final String projectId;

    /** Fails on an invalid file or value: for Gradle. */
    public static DevelocityProperties load(File rootDirectory) {
        return load(rootDirectory, null);
    }

    /**
     * Passes each problem to warning, when not null, and uses the default instead: for Maven, whose extension would
     * otherwise drop every convention on an exception.
     */
    public static DevelocityProperties load(File rootDirectory, Consumer<String> warning) {
        Properties properties = new Properties();
        File file = new File(rootDirectory, FILE_NAME);
        if (file.isFile()) {
            try (InputStream input = new FileInputStream(file)) {
                properties.load(input);
            } catch (IOException | IllegalArgumentException e) {
                String message = "Could not read " + file + ": " + e.getMessage();
                if (warning == null) {
                    throw new IllegalStateException(message, e);
                }
                warning.accept(message + " (ignoring the whole file, projectId and tags included)");
                properties = new Properties();
            }
        }
        return new DevelocityProperties(properties, warning);
    }

    private DevelocityProperties(Properties properties, Consumer<String> warning) {
        this.localCacheEnabled = booleanProperty(properties, "localCacheEnabled", warning);
        this.remoteCacheEnabled = booleanProperty(properties, "remoteCacheEnabled", warning);
        List<String> tags = new ArrayList<>();
        for (String tag : properties.getProperty("tags", "").split(",")) {
            if (!tag.trim().isEmpty()) {
                tags.add(tag.trim());
            }
        }
        this.tags = Collections.unmodifiableList(tags);
        this.projectId = projectId(properties, warning);
    }

    /** The extension and the plugin refuse a project ID with whitespace or over 256 characters, dropping every convention. */
    private static String projectId(Properties properties, Consumer<String> warning) {
        String value = properties.getProperty("projectId", "").trim();
        if (value.isEmpty()) {
            return null;
        }
        if (value.length() <= 256 && value.chars().noneMatch(Character::isWhitespace)) {
            return value;
        }
        String message = FILE_NAME + ": projectId must have no whitespace and at most 256 characters, not '" + value + "'";
        if (warning == null) {
            throw new IllegalArgumentException(message);
        }
        warning.accept(message + " (using no project)");
        return null;
    }

    private static boolean booleanProperty(Properties properties, String key, Consumer<String> warning) {
        String value = properties.getProperty(key, "true").trim();
        if (value.equalsIgnoreCase("true") || value.equalsIgnoreCase("false")) {
            return Boolean.parseBoolean(value);
        }
        String message = FILE_NAME + ": " + key + " must be true or false, not '" + value + "'";
        if (warning == null) {
            throw new IllegalArgumentException(message);
        }
        warning.accept(message + " (using true)");
        return true;
    }

    public boolean isLocalCacheEnabled() {
        return localCacheEnabled;
    }

    public boolean isRemoteCacheEnabled() {
        return remoteCacheEnabled;
    }

    public List<String> getTags() {
        return tags;
    }

    /** The Develocity project of the build, for project-level access control, or null. */
    public String getProjectId() {
        return projectId;
    }

}
```

With the configuration cache, recent Gradle versions track this read: creating or changing the file invalidates the cached configuration. Older versions that support the configuration cache do not track `FileInputStream` or `File.isFile` (see the configuration cache chapter of the Gradle user manual for the version): there, delete `.gradle/configuration-cache` after changing the file. Say so in the README when the organization has such builds.

## Wiring

Load the file once, from the build's root directory, and pass it where the server, the Build Scans and the build cache are configured:

| Project | Root directory                                                                                                    |
| ------- | ----------------------------------------------------------------------------------------------------------------- |
| Gradle  | `settings.getSettingsDir()`, and `project.getRootDir()` in the Gradle 5 path                                      |
| Maven   | `rootDirectory(session)`, below                                                                                   |
| Both    | the same, in the Gradle plugin and the Maven listener, passed to `new DevelocityConventions(context, properties, rootDirectory)`: `properties` for this file, `rootDirectory` for the extra Build Scan items that read a file or run a command (`references/build-scan-data.md`); without such an item, leave the third argument out |

The Gradle plugin calls `DevelocityProperties.load(rootDirectory)`. The Maven listener, in the Maven or the both layout, passes a warning callback, so that a bad value never drops the conventions (`org.slf4j`, which Maven gives its extensions; `maven-core` brings it at compile time):

```java
private static final Logger LOGGER = LoggerFactory.getLogger(ConventionDevelocityListener.class);
...
DevelocityProperties properties = DevelocityProperties.load(rootDirectory, LOGGER::warn);
```

The Maven listener gets a null `session` when the build fails very early, and the Build Scan of that failure still needs the configuration: never dereference it unchecked.

```java
private static File rootDirectory(MavenSession session) {
    if (session != null && session.getRequest().getMultiModuleProjectDirectory() != null) {
        return session.getRequest().getMultiModuleProjectDirectory();
    }
    return new File(System.getProperty("maven.multiModuleProjectDirectory", "."));
}
```

Then, where the server is set:

```java
if (properties.getProjectId() != null) {
    develocity.getProjectId().set(properties.getProjectId());   // Maven and both: develocity.setProjectId(...)
}
properties.getTags().forEach(develocity.getBuildScan()::tag);  // both: buildScan.tag(...)
```

And, with a build cache, in the build cache configuration: the local cache's `enabled` of `references/build-cache.md` `&& properties.isLocalCacheEnabled()`, and the remote one's `&& properties.isRemoteCacheEnabled()`.

## Verify

After the runs of SKILL.md step 7, in the example builds. Write each `develocity.properties` below with the file tool or `printf '%s\n' '<line>' > develocity.properties`, never `echo`: zsh's `echo` turns `\u00zz` into a NUL byte, and the check then fails for the wrong reason.

With a build cache, write `remoteCacheEnabled=false` and run the CI check of `references/build-cache.md` once more: Gradle no longer logs `Using remote Develocity build cache`, and Maven logs `Remote build cache was not enabled in the configuration of the build.` Then add `localCacheEnabled=false`, keeping `remoteCacheEnabled=false` so that no remote entry can answer, and run the cache hit check: the second run no longer loads from the cache.

Then, with or without a build cache, replace the file with each of these lines alone, and run the local-way cache check of `references/build-cache.md` for each:
- `localCacheEnabled=maybe`, with a build cache only;
- `projectId=payments team`;
- `tags=\u00zz`, a malformed escape.

The Gradle build fails each time, naming the key, or the file for the escape. The Maven build logs a warning naming the same, never `Error executing a DevelocityListener callback`, ends with `BUILD SUCCESS`, and the cache check gives the same result as without the file: a Maven listener that calls the Gradle `load(rootDirectory)` fails this check. Delete the file afterwards.

With the cache off, then write `tags=properties-check`, a value no extra Build Scan item uses, and give the user the Build Scan of one more local run, which should show that tag.

## README

The README's "Adjusting a build" section shows the file above, without the cache keys when the cache is off, and says that every key is optional.
