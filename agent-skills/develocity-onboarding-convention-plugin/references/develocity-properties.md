# develocity.properties

A build that applies the convention plugin or extension can adjust it with an optional `develocity.properties` file at its root, next to `settings.gradle(.kts)` or the top-level `pom.xml`. Without the file, the conventions apply as they are.

```properties
# Build caching, both on by default (Gradle builds also need org.gradle.caching=true)
localCacheEnabled=true
remoteCacheEnabled=true

# Tags added to every Build Scan of this build, comma-separated
tags=payments,team-a

# The Develocity project of this build, for project-level access control
projectId=payments
```

The CI rules stay: the remote cache is written on CI only, even with `remoteCacheEnabled=true`. On Gradle 5, the plugin cannot configure the build cache, so the two cache keys have no effect there.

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
        this.localCacheEnabled = Boolean.parseBoolean(properties.getProperty("localCacheEnabled", "true").trim());
        this.remoteCacheEnabled = Boolean.parseBoolean(properties.getProperty("remoteCacheEnabled", "true").trim());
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

With the configuration cache, Gradle tracks the file: creating or changing it invalidates the cached configuration.

## Wiring

Load the file once, from the build's root directory, and pass it where the server, the Build Scans and the build cache are configured:

| Project | Root directory                                                                                                    |
| ------- | ----------------------------------------------------------------------------------------------------------------- |
| Gradle  | `settings.getSettingsDir()`, and `project.getRootDir()` in the Gradle 5 path                                      |
| Maven   | `session.getRequest().getMultiModuleProjectDirectory()`                                                           |
| Both    | the same, in the Gradle plugin and the Maven listener, passed to `new DevelocityConventions(context, properties)` |

Then, where the server is set:

```java
if (properties.getProjectId() != null) {
    develocity.getProjectId().set(properties.getProjectId());   // Maven and both: develocity.setProjectId(...)
}
properties.getTags().forEach(develocity.getBuildScan()::tag);  // both: buildScan.tag(...)
```

And in the build cache configuration, `setEnabled(properties.isLocalCacheEnabled())` for the local cache and `setEnabled(properties.isRemoteCacheEnabled())` for the remote one, instead of `true`.

## Verify

After the runs of SKILL.md step 7, write `remoteCacheEnabled=false` in the example build's `develocity.properties` and run the CI way once more: the remote store attempt is gone. Delete the file afterwards.

## README

The README's "Adjusting a build" section shows the file above, and says that every key is optional.
