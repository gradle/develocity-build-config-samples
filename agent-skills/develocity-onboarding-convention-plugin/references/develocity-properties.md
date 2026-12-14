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

A value other than `true` or `false` fails a Gradle build with the key's name, so that a typo never turns a cache off silently. The Maven extension catches the listener's exception instead: it logs `Error executing a DevelocityListener callback`, and the build goes on without any of the conventions. Say so in the README's "Adjusting a build" section.

## The class

`DevelocityProperties.java`, next to the other sources (Gradle, Maven), or in the common module (both). Java 8:

```java
package <package>;

import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Properties;

/**
 * The optional develocity.properties file at the root of a build, which adjusts the conventions for that build.
 */
public final class DevelocityProperties {

    public static final String FILE_NAME = "develocity.properties";

    private final boolean localCacheEnabled;
    private final boolean remoteCacheEnabled;
    private final List<String> tags;
    private final String projectId;

    public static DevelocityProperties load(File rootDirectory) {
        Properties properties = new Properties();
        File file = new File(rootDirectory, FILE_NAME);
        if (file.isFile()) {
            try (InputStream input = new FileInputStream(file)) {
                properties.load(input);
            } catch (IOException e) {
                throw new UncheckedIOException("Could not read " + file, e);
            }
        }
        return new DevelocityProperties(properties);
    }

    private DevelocityProperties(Properties properties) {
        this.localCacheEnabled = booleanProperty(properties, "localCacheEnabled");
        this.remoteCacheEnabled = booleanProperty(properties, "remoteCacheEnabled");
        List<String> tags = new ArrayList<>();
        for (String tag : properties.getProperty("tags", "").split(",")) {
            if (!tag.trim().isEmpty()) {
                tags.add(tag.trim());
            }
        }
        this.tags = Collections.unmodifiableList(tags);
        String projectId = properties.getProperty("projectId", "").trim();
        this.projectId = projectId.isEmpty() ? null : projectId;
    }

    private static boolean booleanProperty(Properties properties, String key) {
        String value = properties.getProperty(key, "true").trim();
        if (value.equalsIgnoreCase("true") || value.equalsIgnoreCase("false")) {
            return Boolean.parseBoolean(value);
        }
        throw new IllegalArgumentException(FILE_NAME + ": " + key + " must be true or false, not '" + value + "'");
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

After the runs of SKILL.md step 7, with a build cache, write `remoteCacheEnabled=false` in the example build's `develocity.properties` and run the CI check of `references/build-cache.md` once more: Gradle no longer logs `Using remote Develocity build cache`, and Maven logs `Remote build cache was not enabled in the configuration of the build.` Then add `localCacheEnabled=false`, keeping `remoteCacheEnabled=false` so that no remote entry can answer, and run the cache hit check: the second run no longer loads from the cache. Then `localCacheEnabled=maybe`: the Gradle build fails, naming the key; the Maven build logs `Error executing a DevelocityListener callback` and passes. Delete the file afterwards. With the cache off, write `tags=properties-check` instead, a value no extra Build Scan item uses, and give the user the Build Scan of one more local run, which should show that tag.

## README

The README's "Adjusting a build" section shows the file above, without the cache keys when the cache is off, and says that every key is optional.
