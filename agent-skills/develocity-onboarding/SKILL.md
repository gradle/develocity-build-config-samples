---
name: develocity-onboarding
description: Onboards a repository to Develocity Build Scans. Detects the build tool (Maven, Gradle, npm, sbt, Bazel), adapts the official configuration sample, wires the access key into CI, checks the build still loads, and opens a pull request. Leaves the build cache off; the develocity-onboarding-build-cache skill turns it on. Use when asked to onboard a project or repository to Develocity, integrate a build with a Develocity server, or add Build Scan configuration.
license: Apache-2.0
compatibility: Needs git and network access. The GitHub CLI (gh) is optional; it is only used for GitHub repositories. Needs the develocity-onboarding-shared folder installed next to it.
---

# Develocity onboarding

Integrate a repository with Develocity, and hand the result over as a reviewable pull request.

The pull request publishes Build Scans and nothing else. The build cache stays off: it is the next
step, with the `develocity-onboarding-build-cache` skill, once Build Scans arrive. The one exception
is a migration from Gradle Enterprise, which keeps the cache the build already had.

The configuration comes from the `common-develocity-*-configuration` samples in the same repository as
this skill, [develocity-build-config-samples](https://github.com/gradle/develocity-build-config-samples).
The skill fetches them from `main` at run time, so it always uses their most up-to-date version.
The goal is to automate the onboarding and apply the *Modifications* described below.

Reference files (read only the ones the run needs):

- `references/<tool>.md`: the modifications, merge rules and checks for one build tool: `maven.md`,
  `gradle.md`, `sbt.md`, `npm.md`, `bazel.md`
- `shared/references/ci-providers.md`: CI provider to the environment variable that identifies it
- `references/gradle-enterprise-migration.md`: for a build that still uses Gradle Enterprise

## Shared

This skill uses the shared folder `develocity-onboarding-shared`, installed next to this skill's directory: `shared/<file>` below means `../develocity-onboarding-shared/<file>` from this skill's directory. If it is missing, stop and give the install command of this skill's README. Read `shared/references/rules.md` before the first step: its rules hold throughout. When a step points to a shared file, read that file before doing the step: the step is not done without it.

## Inputs

| Input | Required | Default |
| --- | --- | --- |
| Repository | no | the current working directory |
| Develocity server URL | no | asks the user |
| Tracking reference | no | none; an issue, JIRA ticket or other URL the pull request must cite |
| `allowUntrusted` | no | left out of the generated config |
| CI provider | no | detected from the repository |

Notes
- Ask for the server URL if it was not given (do not invent one)
- Never ask for, read, or write an access key: it is supplied at build time
- If a repository URL was given instead of a local path, clone it into a scratch directory and work there

## 1. Detect the build tool

Inspect the repository root to find a match.
When several build tools coexist (Gradle and Maven, sbt and Bazel, a `package.json` beside a JVM build), list
them to the user with the marker each was found by, and ask which ones to onboard. Onboard each one chosen.

| Marker | Tool | Sample directory | Files to take |
| --- | --- | --- | --- |
| `settings.gradle.kts`, else `build.gradle.kts` | Gradle (Kotlin) | `common-develocity-gradle-configuration-kotlin` | `settings.gradle.kts` |
| `settings.gradle`, else `build.gradle` or `gradlew` alone | Gradle (Groovy) | `common-develocity-gradle-configuration-groovy` | `settings.gradle` |
| `pom.xml` | Maven | `common-develocity-maven-configuration` | `.mvn/develocity.xml`, `.mvn/extensions.xml` |
| `build.sbt` | sbt | `common-develocity-sbt-configuration` | `build.sbt`, `project/plugins.sbt` |
| `MODULE.bazel`, `WORKSPACE`, `WORKSPACE.bazel` | Bazel | `common-develocity-bazel-configuration` | `.bazelrc` |
| `package.json` | npm | `common-develocity-npm-configuration` | `develocity.config.js` (written as `.cjs` in an ES module package) |

Take only those files. The samples are working projects, so they also carry other files not relevant to our context.

## 2. Check for existing configuration

Look for Develocity, Gradle Enterprise or other build infrastructure the build already relies on:

- **Already onboarded**: an existing `develocity` block or `.mvn/develocity.xml`. Report what is
  configured and stop rather than opening a PR. Mention the usual next steps: the
  `develocity-onboarding-build-cache` skill when the build does not use the Develocity build cache
  yet, the `develocity-onboarding-artifact-setup-cache` skill to turn on the Artifact Cache and
  Setup Cache in CI, and for Gradle and Maven the `develocity-onboarding-predictive-test-selection`
  skill.
- **Gradle Enterprise**: `com.gradle.enterprise`, `com.gradle.build-scan`,
  `gradle-enterprise-maven-extension`, `.mvn/gradle-enterprise.xml` or `sbt-gradle-enterprise`. This is
  a migration: follow `references/gradle-enterprise-migration.md`.
- **Another build event backend** (Bazel): a `--bes_backend` or `--bes_results_url` pointing at
  another service (BuildBuddy, EngFlow). Bazel takes a single BES backend, so the Develocity
  configuration would silently replace one the build relies on. Stop and ask the user: replace it,
  or abandon. A remote cache on another service is not affected: onboarding adds no cache.

## 3. Detect the CI provider

Unless the provider was given as an input, infer it from the repository: `.github/workflows/`,
`Jenkinsfile`, `.gitlab-ci.yml`, `.teamcity/`, `.circleci/`, `azure-pipelines.yml`, `.buildkite/`,
`bitbucket-pipelines.yml`, `.travis.yml`, `bitrise.yml`, `bamboo-specs/`.

Read the provider's environment variable out of `shared/references/ci-providers.md`. If the provider is not
listed there, search the web for its predefined environment variables, pick one that is always set
and unique to it, and tell the user the row to add, with a link to the vendor's page. Do not edit
the reference file yourself: it usually sits in a shared checkout.

**Several providers can match**, GitHub Actions for pull requests and Jenkins for releases, say.
Take every provider whose marker is present and make the CI check an OR of their variables, so a
build on any of them counts as CI; each tool's reference file shows the combined form. List the
providers and variables in the pull request, and wire the key into each pipeline in step 6.

If no provider can be identified (the pipeline may be defined outside the repository, as with a
Jenkins job configured on the server), ask the user which CI runs the build. Fall back to `CI` only
when they do not know, and note in the pull request that it is a guess.

From here on, `<CI_VAR>` stands for that check: one variable, or the OR of several.

## 4. Fetch the sample

```
https://raw.githubusercontent.com/gradle/develocity-build-config-samples/main/<sample directory>/<file>
```

If a sample no longer looks like what *Modifications* describes (a block was renamed, the DSL changed, 
a condition is already expressed differently), the sample's structure wins and the modifications still apply 
to whatever now plays that role.

## 5. Modifications

The samples are meant to be changed: they hard-code `CI`, hard-code a server, and turn the build cache on. Every change below is required.

- **Server URL**: the input, replacing `https://develocity-samples.gradle.com` (Bazel's sample uses a `<<develocity-server>>` placeholder, and takes the host only).
- **`allowUntrusted` / `allowUntrustedServer`: delete the whole line unless the input was given.** A server with a trusted certificate does not need it.
- **CI detection**: replace the sample's `CI` check with `<CI_VAR>` from step 3, testing for *presence*, never for a value.
- **Background Build Scan upload**: on when not CI, off on CI.
- **Build cache off**: leave out the samples' `buildCache` block (Gradle, Maven) and `--remote_cache`
  line (Bazel), and the Gradle sample's `gradle.properties`. The Maven extension and sbt plugin turn
  their cache on by default, so for them the reference file writes it off explicitly. The
  `develocity-onboarding-build-cache` skill turns it on.

Then apply the tool-specific changes in `references/<tool>.md`. They are required too, merge rules
included: the target's existing files are extended, never replaced.

Drop the samples' comments. They are written for someone reading the sample, not for the project that
ends up with the file: `.mvn/develocity.xml` carries a paragraph about Jenkins credential plugins, and
`build.sbt` opens by explaining that you configure the plugin by adding this block to `build.sbt`.
Both read as leftovers once applied, as does anything saying "adjust to your CI provider" or "adjust
to your Develocity server": that adjustment has been made. Ship the configuration on its own.

The exception is the comments the reference files prescribe verbatim, such as the `.bazelrc` block:
they explain flags whose removal silently breaks a build, so they stay.

## 6. Wire the access key into CI

The build publishes nothing without a key, so this belongs in the same change. How a secret reaches
the build is provider-specific and changes over time, so **look it up rather than assuming**. 
Search the vendor's own documentation for how a secret becomes an environment variable in that provider's
pipeline file, and settle two questions before touching anything:

1. **Is the secret injected into every job automatically?** Several providers do this once the
   variable exists in their UI. Then the pipeline file needs no change at all, and the pull request
   just has to say precisely what to create and where.
2. **Does it need mapping per job or per step?** Some providers deliberately keep secrets out of the
   environment until a step opts in, so a single job-level declaration silently yields nothing.

Apply what the documentation says, for every provider found in step 3. If the search settles neither
question, leave the pipeline file alone and write what you found in the pull request. When the
pipeline is not defined in the repository (a job configured on the CI server, a shared pipeline
library), change nothing there and say in the pull request what has to change, and where.

The result should read like this (an illustration of the shape, not a recipe to copy):

```yaml
    env:
      DEVELOCITY_ACCESS_KEY: ${{ secrets.DEVELOCITY_ACCESS_KEY }}
```

npm and Bazel need more than the key: see *CI wiring* in their reference files.

Never create the secret, and never put its value in a file.

### The secret's value

The value differs by tool, and getting it wrong means every build fails to authenticate. The pull
request must spell out the exact value for the tool it configures:

| Tool | `DEVELOCITY_ACCESS_KEY` value |
| --- | --- |
| Gradle, Maven, sbt, npm | `<server host>=<access key>`, e.g. `develocity.example.com=abc123…` |
| Bazel | `<access key>` alone, as it goes into `Authorization: Bearer` |

The server host is the URL's host, without scheme or path. The key comes from the server under
*My settings → Access keys*.
The key CI uses must belong to an account that can publish Build Scans, often a dedicated CI
account rather than a person's. The build cache skill later needs the same account to write to the
build cache, so a dedicated account is worth creating now.

## 7. Resolve versions

The sample's versions are usually current, but check: a sample can lag a release.

```
curl -s https://plugins.gradle.org/m2/com/gradle/develocity/com.gradle.develocity.gradle.plugin/maven-metadata.xml
curl -s https://plugins.gradle.org/m2/com/gradle/common-custom-user-data-gradle-plugin/com.gradle.common-custom-user-data-gradle-plugin.gradle.plugin/maven-metadata.xml
curl -s https://repo1.maven.org/maven2/com/gradle/develocity-maven-extension/maven-metadata.xml
curl -s https://repo1.maven.org/maven2/com/gradle/common-custom-user-data-maven-extension/maven-metadata.xml
curl -s https://repo1.maven.org/maven2/com/gradle/sbt-develocity_2.12_1.0/maven-metadata.xml
curl -s https://repo1.maven.org/maven2/com/gradle/sbt-develocity-common-custom-user-data_2.12_1.0/maven-metadata.xml
npm view @gradle-tech/develocity-agent version
```

Take `<release>` from each rather than `<latest>`, which can be a pre-release, and skip any `-rc`
or `-milestone` version. If a lookup fails, keep the sample's version.

Then check it against the build tool the repository actually uses: the Gradle wrapper in
`gradle/wrapper/gradle-wrapper.properties`, the Maven wrapper in `.mvn/wrapper/maven-wrapper.properties`, `project/build.properties` for sbt.
Without a wrapper, ask the installed `gradle --version` / `mvn --version` and say in the pull request
that the project does not pin one.
On a mismatch, use the newest compatible version and call it out rather than shipping a config that will not load.

## 8. Check it loads

Run the cheapest command that parses the configuration, from the repository root, with the versions
step 7 settled. What is checked must be what ships:

| Tool | Command |
| --- | --- |
| Gradle | `./gradlew help --no-scan`, or `gradle help --no-scan` without a wrapper |
| Maven | `./mvnw -B -ntp validate`, or `mvn -B -ntp validate` without a wrapper |
| sbt | `sbt about`, then `sbt "print develocityConfiguration"` to see the resolved settings |
| npm | see *Check* in `references/npm.md` |
| Bazel | `bazel build --nobuild --announce_rc //...` (`bazel info` does not apply the `build` config) |

What is being checked is that the build still loads and the configuration resolves the way it was
meant to. 

**Then check the build cache stayed off**, since this pull request publishes Build Scans only. Skip
this for a Gradle Enterprise migration that kept its cache: check instead that the cache resolves as
it did before.

| Tool | Command | Expect |
| --- | --- | --- |
| Maven | `./mvnw -B -ntp -X validate` | `Not using the build cache: Neither the local or remote build cache were enabled` |
| sbt | `sbt "print develocityConfiguration"` | `LocalBuildCacheImpl(false,…` and `RemoteBuildCacheImpl(false,…` |
| Bazel | the `--announce_rc` output above | no `--remote_cache` added by this change; an existing one on another service is unchanged |

Gradle needs no check: without a `buildCache` block the Develocity plugin adds no cache. A build
that already had `org.gradle.caching=true` keeps its own local cache, unchanged.

**A published Build Scan is not the bar.** Publishing needs an access key, which usually only exists
once the reviewer creates the secret, so a build that logs a credential error has still passed this
check. If a scan does go up, say so, but never hold the pull request for one, and never create a key to manufacture it. 
If the build tool is not available locally, say so in the pull request instead of claiming it was checked.

**Never commit on the default or integration branch** (`main`, `master`, `develop`, or whatever the
repository merges into). If the checkout is on one, read the target's branch naming first (step 9)
and create a branch; if the user already checked out a feature branch, commit there. Commit only the
files this skill changed: configuration, pipeline, `.gitignore`, lockfile, scripts. Check
`git status` before staging rather than after pushing. If step 9 later settles a different name for
a branch this skill created, an issue key say, rename it with `git branch -m` before pushing.

## 9. Prepare and open the pull request

Open the pull request as `shared/references/pull-request.md` says. Keep the description short: what was added, what changes for the people building the project, and
what the reviewer still has to do:

```
Publishes Build Scans to <Develocity server URL>.

- <files added or changed, with the plugin or extension versions>
- The <workflow/pipeline> exports DEVELOCITY_ACCESS_KEY from a secret
- CI is detected via <ENV_VAR> (<provider>)
- <one line per behaviour change, see below>

Checked with <command> on <tool version>: <what it showed>. 
<Scan published, or the configuration resolved as intended; publishing needs the secret below.>

Before merging: add DEVELOCITY_ACCESS_KEY as a repository secret, with the value
<the exact format for this tool, from step 6: `<server host>=<key>`, or the bare key for Bazel>.
Get a key from <server> → My settings → Access keys; see <the tool's authentication docs, from the table below>.
```

| Tool | Authentication docs |
| --- | --- |
| Gradle | https://docs.develocity.ai/gradle/current/gradle-plugin/#authenticating |
| Maven | https://docs.develocity.ai/maven/current/maven-extension/#authenticating |
| sbt | https://docs.develocity.ai/sbt/current/sbt-plugin/#authenticating |
| npm | https://docs.develocity.ai/npm/current/npm-agent/#authenticating-with-develocity |
| Bazel | https://docs.develocity.ai/bazel/current/bazel-config/#authenticating |

**Behaviour changes** are anything a maintainer would otherwise first notice in their own builds.
State each as what changed, without commentary:

- `NODE_OPTIONS` now inherited by the scripts that override it, each one listed
- a test reporter added, or one that replaces the console reporter

The "Checked with" line is the outcome of step 8, the cache check included. Write what actually ran
and what it showed, including a check that could not run. 

Mention `allowUntrusted` only when it was set. Leaving it out is the normal case and needs no line in the description. 
Add anything that was guessed, and nothing else.

## 10. Follow the checks

Follow the checks as `shared/references/checks.md` says. Then, for a Gradle, Maven, sbt or Bazel
build, name the next step: the `develocity-onboarding-build-cache` skill turns on the build cache
once the secret exists and Build Scans arrive.

## Rules

The rules of `shared/references/rules.md` hold, and:

- **Never commit an access key**, in any file, including `.bazelrc`.
- **Every step that produces something remote is confirmed**, not only the linked issue and the pull
  request in step 9: an issue, a ticket, a fork, a branch or a commit pushed to a shared remote.
- **Existing infrastructure is never replaced silently.** Another build event backend means stop
  and ask (step 2).
- **CI is detected by the provider's own environment variable**, not `CI`: the samples' `CI` check
  leaves Jenkins, TeamCity, Bamboo and GoCD builds looking local, uploading Build Scans in the
  background. The build cache skill reuses this check for its store gate.
- **The build cache stays off.** Turning it on is the `develocity-onboarding-build-cache` skill's
  job, so a maintainer reviewing this pull request only has Build Scans to decide on. A Gradle
  Enterprise migration keeps the cache the build already had
  (`references/gradle-enterprise-migration.md`).
- **A missing access key must never fail the build.** Bazel does not degrade on its own, hence
  `--bes_upload_mode=nowait_for_upload_complete` and the key-gated `--bes_header`. Check this on the
  pull request's own CI run, which is the first build to execute with no secret configured.
