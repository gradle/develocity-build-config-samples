# Extra Build Scan data

Common Custom User Data already captures CI links and job data, Git data, the OS, the IDE and more. The convention plugin adds what is specific to the organization, in `CaptureOrganizationalMetadataAction`, which runs in the background so it never slows the build down.

## Questions

For each item the user wants, ask:

| Question               | Example answers                                                                                         |
| ---------------------- | ------------------------------------------------------------------------------------------------------- |
| Name in the Build Scan | `Team`, `Business unit`, `Cost center`                                                                  |
| Where the value is     | an environment variable, a system property, the first line of a file, a command's output, a fixed value |
| When                   | always, CI only, local only                                                                             |
| Searchable             | yes: a tag, a custom value and a link to all the Build Scans with that value; no: a custom value only   |

Offer the searchable form only for values with few distinct values (team, business unit, region). User names, emails, paths and IDs are custom values only: a tag per value floods the Build Scan list. When a value may be sensitive (a token, a password), do not capture it.

## Code

The action's class and method differ per project, the body does not:

| Project | Class implements                                       | Method                                      |
| ------- | ------------------------------------------------------ | ------------------------------------------- |
| Gradle  | `Action<BuildScanConfiguration>`                       | `execute(BuildScanConfiguration buildScan)` |
| Maven   | `Consumer<BuildScanApi>`                               | `accept(BuildScanApi buildScan)`            |
| Both    | `Consumer<BuildScanConfigurable>` in the common module | `accept(BuildScanConfigurable buildScan)`   |

Replace the commented example and `MY_ORGANIZATION_ID_NAME` with one constant per item, and a body like this one. Gradle is shown; for the others, `buildScan` is a `BuildScanApi` or `BuildScanConfigurable`, and the server is the `Supplier<String> getDevelocityServer` field, passed as is to `Utils.captureProperty`.

For an item captured on CI or locally only, pass the CI flag to the action's constructor, from where it is created: `new CaptureOrganizationalMetadataAction(develocityServer, isCi())`, and keep it in a `private final boolean ci` field. Do not read `<CI_VAR>` again in the action.

```java
    private static final String TEAM = "Team";
    private static final String COST_CENTER = "Cost center";

    @Override
    public void execute(BuildScanConfiguration buildScan) {
        capture(buildScan, TEAM, System.getenv("ACME_TEAM"), true);
        if (!ci) {
            capture(buildScan, COST_CENTER, System.getProperty("acme.costCenter"), false);
        }
    }

    private void capture(BuildScanConfiguration buildScan, String name, String value, boolean searchable) {
        if (value == null || value.trim().isEmpty()) {
            return;
        }
        if (searchable) {
            Utils.captureProperty(buildScan, name, value.trim(), develocityServer);
        } else {
            buildScan.value(name, value.trim());
        }
    }
```

A value that is not there is left out, without an error. A command's error output is discarded, so a warning never becomes the value. The project targets Java 8: no `var`, `isBlank()` or `Files.readString`.

With the configuration cache, Gradle 7.4 and newer track the action's `System.getenv` and `System.getProperty` reads as configuration inputs. Gradle 6.6 to 7.3 do not: there, a changed value is only picked up once the cached configuration is invalidated. When the organization has such builds and uses the configuration cache, say so in the README.

The first line of a file, relative to the build's root directory for a project file, or absolute. A relative path is resolved against the root directory, never the working directory, which differs when a build runs from a subproject, with `-p` or with `-f`: pass the root directory to the action's constructor, from where it is created, as `references/develocity-properties.md` loads it, and keep it in a `private final File rootDirectory` field. In the both layout the action is created in `DevelocityConventions`, in the common module: the Gradle plugin and the Maven listener pass the root directory to its constructor too, as the third argument of `new DevelocityConventions(context, properties, rootDirectory)` (`references/develocity-properties.md`), which keeps it in a field for the action.

```java
    private String firstLine(String path) {
        try {
            java.nio.file.Path file = rootDirectory.toPath().resolve(path);
            java.util.List<String> lines = java.nio.file.Files.readAllLines(file);
            return lines.isEmpty() ? null : lines.get(0);
        } catch (java.io.IOException e) {
            return null;
        }
    }
```

A command's first output line, run in the build's root directory, with the same `rootDirectory` field and constructor argument as `firstLine` (add them when the action has no file source), with a timeout so a hanging command never holds the build. The output goes to a temporary file, never a pipe: a command that writes more than the pipe holds would block until the timeout, and its value would be lost.

```java
    private String commandOutput(String... command) {
        java.io.File output = null;
        try {
            output = java.io.File.createTempFile("build-scan-data", ".txt");
            Process process = new ProcessBuilder(command)
                    .directory(rootDirectory)
                    .redirectOutput(output)
                    .redirectError(ProcessBuilder.Redirect.appendTo(new java.io.File(System.getProperty("os.name").startsWith("Windows") ? "NUL" : "/dev/null")))
                    .start();
            if (!process.waitFor(10, java.util.concurrent.TimeUnit.SECONDS)) {
                process.destroyForcibly();
                return null;
            }
            if (process.exitValue() != 0) {
                return null;
            }
            try (java.io.BufferedReader reader = java.nio.file.Files.newBufferedReader(output.toPath(), java.nio.charset.StandardCharsets.UTF_8)) {
                return reader.readLine();
            }
        } catch (java.io.IOException e) {
            return null;
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return null;
        } finally {
            if (output != null) {
                output.delete();
            }
        }
    }
```

Add only the helpers the items use, and the imports they need instead of the qualified names. Keep `Utils.capturePropertyError` only when an item reports its errors with it; else remove it. When the user has no item, remove the commented example and leave `execute`/`accept` empty, with a one-line comment pointing to the README section on adding Build Scan data.

## README

List each item in the README's "What it configures" section: its name, where it comes from, when, and whether it is searchable.
