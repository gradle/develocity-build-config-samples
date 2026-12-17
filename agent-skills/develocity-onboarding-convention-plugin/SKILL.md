---
name: develocity-onboarding-convention-plugin
description: Creates an organization-wide Develocity convention Gradle plugin, Maven extension, or both, as a standalone project ready to push to the organization's source control. Applies the Develocity and Common Custom User Data plugins with the organization's server, CI detection, extra Build Scan data and, when asked, the build cache, and adds publishing to the organization's repository, versioning, release notes, build and release pipelines, and a README. Use when asked to create a convention plugin or extension that holds an organization's Develocity configuration in one place.
license: Apache-2.0
compatibility: Needs git, bash (Git Bash or WSL on Windows), curl, a JDK 17 or newer, and network access to github.com, Maven Central and the Gradle Plugin Portal (or their mirrors). Gradle projects also fetch the Gradle distribution from services.gradle.org, and a JDK 8 through the foojay toolchain resolver (api.foojay.io and the JDK vendor's download host) when none is installed. Ruby, if installed, checks generated YAML pipelines. Needs an API-enabled access key and develocity-onboarding-shared next to it.
---

# Develocity convention plugin

Create a project that holds an organization's Develocity configuration in one place: a Gradle plugin, a Maven extension, or both. Every build of the organization then applies it instead of carrying its own copy of the configuration.

The project starts from the `convention-develocity-*` samples of [develocity-build-config-samples](https://github.com/gradle/develocity-build-config-samples), taken from `main` at run time, so that the project starts from the Develocity and Common Custom User Data versions the samples pin, which are kept up to date but can lag a release behind. The skill then adds what the samples leave to the organization: names, server, CI detection, extra Build Scan data, publishing, versioning, release notes, pipelines and README.

The result is a new local Git repository with one commit. The skill never pushes it: the user pushes it to their organization's source control.

## Shared

This skill uses the shared folder `develocity-onboarding-shared`, installed next to this skill's directory: `shared/<file>` below means `../develocity-onboarding-shared/<file>` from this skill's directory. If it is missing, stop and give the install command of this skill's README. Read `shared/references/rules.md` before the first step: its rules hold throughout. When a step points to a shared file, read that file before doing the step: the step is not done without it.

## Inputs

| Input                  | Default                                              | Example                                                                 |
| ---------------------- | ---------------------------------------------------- | ----------------------------------------------------------------------- |
| Build tools            | asked                                                | Gradle, Maven, or both                                                  |
| Group ID               | asked                                                | `com.acme`                                                              |
| Artifact ID            | asked                                                | `acme-develocity-conventions`                                           |
| Develocity URL         | asked                                                | `https://develocity.acme.com`                                           |
| Develocity version     | the server's, from the API check of step 1           | `2025.3`, for a self-hosted server                                      |
| CI provider            | asked                                                | GitHub Actions, GitLab CI, Jenkins                                      |
| CI variable            | the variable of each CI provider the organization's builds run on, from `shared/references/ci-providers.md` (the CI provider's alone, non-interactive) | `GITHUB_ACTIONS`, or `GITHUB_ACTIONS` and `JENKINS_URL` |
| Extra Build Scan data  | asked (none, non-interactive)                        | team from `ACME_TEAM`, cost center from a system property               |
| Build cache            | asked, off pre-selected (off, non-interactive)       | off (Build Scans only), CI only, or CI and local builds                 |
| Publication repository | asked                                                | `https://repo.acme.com/artifactory/libs-release-local`                  |
| Credential variables   | asked                                                | `ACME_REPO_USERNAME`, `ACME_REPO_PASSWORD`                              |
| Repository mirrors     | the public repositories                              | the organization's mirror of Maven Central and the Gradle Plugin Portal |
| Target directory       | `./<artifact ID>`                                    | a path                                                                  |
| Scratch directory      | a new temporary directory                            | a path, for the sample and the verification                             |
| Anonymous Build Scans  | no: publishing needs an access key                   | yes, when the server allows anonymous Build Scan publication            |
| Interactive            | yes                                                  | no (non-interactive: never asks, see Interactive mode)                  |

Never ask for or write a credential or an access key: the project only names the variables that hold them, and CI supplies them. The user's own key is read only by `shared/scripts/develocity-api.sh`, for the API check of step 1.

## Interactive mode

When not interactive, as `shared/references/interactive-mode.md` says, and:

- Step 1: when an input without a default is missing, stop before creating anything and list the missing inputs. Extra Build Scan data defaults to none, and the build cache to off. The CI variable defaults to the CI provider input's variable alone, and the hand-over says it is the only one checked. A CI provider that is not in `shared/references/ci-providers.md` gives no CI variable default: without the variable, stop and list it as missing.
- Step 8: show the summary, then stop.

## 1. Collect the inputs

Ask for each input that was not given, all in one message, with its example. Then check them:

- Group ID: a Maven group ID of dot-separated parts, each a lowercase letter followed by lowercase letters, digits, `-` or `_` (`com.acme`), and no part a Java keyword or `true`, `false` or `null`.
- Artifact ID: a lowercase letter, then lowercase letters, digits and `-`, not ending with `-`: `acme-` with `com.acme` would give the plugin ID `com.acme.`.
- Develocity URL: `https://`, no trailing `/`. Check the API access with it, as `shared/references/develocity-api.md` says, and stop when it fails, with the table's message. The example builds of step 7 publish Build Scans to this server with the user's key, whose user also needs the "Publish Build Scans" permission, unless the server allows anonymous Build Scans.
- Develocity version: the server's version, from the API check, e.g. `2025.3`. The Develocity Gradle plugin and Maven extension the samples pin need a recent enough server ([compatibility](https://docs.develocity.ai/compatibility/)). When the server is older, use the newest plugin and extension versions it supports, in the project and its examples, and say so in the hand-over: an older server refuses the Build Scans of a newer plugin. Never ask for an access key to read the version from the server.
- CI provider: the provider of this project's pipelines. GitHub Actions, GitLab CI or Jenkins get both pipelines (`references/ci-pipelines.md`). Another provider gets the commands in the README instead, and the user writes the pipeline.
- CI variable: the organization's builds may run on other CI providers than this project's pipelines. Ask which ones, and take each one's variable from `shared/references/ci-providers.md`; with several, the plugin `||`s them. A provider missing from the table has no default: ask for its variable. A CI build whose variable the plugin does not check is treated as local: its Build Scans upload in the background, and it never writes to the remote build cache.
- Credential variables: names only, e.g. `ACME_REPO_USERNAME`: the CI secrets that hold the publication credentials. A Gradle build reads them as Gradle properties, which the release pipeline sets from these secrets (`references/ci-pipelines.md`). With GitHub Packages as the publication repository (`https://maven.pkg.github.com/<owner>/<repo>`), they are `GITHUB_ACTOR` and `GITHUB_TOKEN`, and nothing else is needed.
- Target directory: it must not exist, or be empty.

For the build cache, offer the three choices of `references/build-cache.md`, with off pre-selected, and say what each means for the organization's builds.

For the extra Build Scan data, ask what the organization wants on every Build Scan beyond what Common Custom User Data captures (CI links, Git data, OS, IDE), and how to get it. `references/build-scan-data.md` lists the questions and the code. When the user has nothing to add, leave the sample's commented example out of the project.

The names used everywhere below:

| Name                  | Gradle                                 | Maven                 | Both                                                                                   |
| --------------------- | -------------------------------------- | --------------------- | -------------------------------------------------------------------------------------- |
| `<package>`           | the group ID, `-` replaced by `_`      | the same              | the same                                                                               |
| Gradle plugin ID      | `<group ID>.<plugin name>`             |                       | `<group ID>.<plugin name>`                                                             |
| Artifacts             | `<artifact ID>`, and the plugin marker | `<artifact ID>`       | `<artifact ID>-common`, `<artifact ID>-gradle-plugin`, `<artifact ID>-maven-extension` |
| `<Maven artifact ID>` |                                        | `<artifact ID>`       | `<artifact ID>-maven-extension`                                                        |
| Reference             | `references/gradle.md`                 | `references/maven.md` | `references/shared.md`                                                                 |

`<plugin name>` is the artifact ID without a leading `<last part of the group ID>-`, so the plugin ID does not repeat it: `com.acme` and `acme-develocity-conventions` give `com.acme.develocity-conventions`. `<Organization>` is the last part of the group ID, capitalized (`Acme`), unless the user named it.

## 2. Fetch the sample

Download `main` once, and extract only the sample directory the reference names:

```bash
set -o pipefail
mkdir -p <scratch dir>/samples
curl -sSfL https://codeload.github.com/gradle/develocity-build-config-samples/tar.gz/refs/heads/main \
  | tar -xz -C <scratch dir>/samples --strip-components=1 \
    develocity-build-config-samples-main/<sample directory>
```

Copy the files into the target directory as the reference says. Keep the wrapper files (`gradlew`, `gradle/wrapper/`, `mvnw`, `.mvn/wrapper/`) and their executable bit. Write a `.gitattributes`, so the Windows scripts keep their line endings whatever the committer's Git settings:

```
* text=auto
*.bat text eol=crlf
*.cmd text eol=crlf
gradlew text eol=lf
mvnw text eol=lf
*.sh text eol=lf
*.jar binary
```

## 3. Name and configure

Apply `references/<gradle | maven | shared>.md`: the group and artifact IDs, the Java package, the plugin ID, the Develocity URL, the CI variable and the repository mirrors. Configure the build cache as `references/build-cache.md` says for the input.

Then add the optional `develocity.properties` of `references/develocity-properties.md`, with which a build adds Build Scan tags, sets its Develocity project for project-level access control and, with a build cache, turns the local or remote cache off.

Every `CHANGE ME` comment of the sample is a decision: make it with the inputs, then remove the comment. Keep the sample's other comments, except the class Javadoc that calls it "an example": make it `Applies and configures the Develocity <Gradle plugin | Maven extension> for <Organization>.` In the plugin's error messages, "the Convention Develocity plugin" becomes "the <Organization> Develocity convention plugin".

## 4. Extra Build Scan data

Implement each item in `CaptureOrganizationalMetadataAction`, as `references/build-scan-data.md` shows.

## 5. Publishing, versioning and release notes

Apply `references/release.md`: publishing to the publication repository with the credential variables, the version `1.0.0` in one place, `CHANGELOG.md` with the notes of `1.0.0`, and `release.sh`, which publishes a version once its notes are written.

## 6. Pipelines and README

Add the build and release pipelines of the CI provider from `references/ci-pipelines.md`, and write `README.md` from `references/project-readme.md`.

## 7. Verify

Pass `-Dmaven.repo.local=<scratch dir>/m2` to every command below, including the examples, so the project's artifacts stay out of the user's `~/.m2/repository`. The Develocity extension still uses `~/.m2/.develocity`, where it reads the developer's access key and keeps its local build cache, and the Maven wrapper installs Maven in `~/.m2/wrapper/dists`.

1. Build and publish locally, as the reference shows. Both must pass.
2. Run each example build the local way (no `<CI_VAR>`), then the CI way (`<CI_VAR>` set), with the commands of the reference, which turn the build cache off: these runs only check the Build Scans, and a CI-way run with the developer's own key must never write to the shared remote cache. Set each extra Build Scan item's environment variable or system property to a sample value, e.g. `ACME_TEAM=verify`. A command or file item sends what the machine gives, e.g. the developer's real Git user name: tell the user before the runs, or override it for them (`GIT_CONFIG_COUNT`, a scratch file). Expect, both ways, `Publishing Build Scan to Develocity...`, which proves the plugin or extension is applied, then a Build Scan link on the Develocity URL, which proves it points at the right server. The link needs an access key for that server. Without one, only the server's own refusal proves the same, on both tools: `The Develocity server (<host>) rejected ...` or `... denied ...`, e.g. `rejected the request due to authentication being required`, with `<host>` the Develocity URL's host. Anything else means the server was not reached, since a mistyped or unreachable URL gives the same: Gradle's `Publishing failed.` (`appears to be unavailable`, `was not from Develocity`, ...) or `A network error occurred.`, and Maven's `Unexpected error while contacting Develocity server at <URL>` or a warning ending `contacting Develocity: <HTTP status>`. Report the server as not reached, tell the user, and say so in the hand-over: with the build cache off, this is the only check that contacts the server.
3. The build cache checks of `references/build-cache.md`, for the chosen build cache, off included: they read the configuration the build resolved. With a cache, they also prove the CI variable is read. With the cache off, the local and CI ways look the same: say that the CI variable is not checked locally.
4. The extra Build Scan data is for the user to check: give them the Build Scan links of both runs, and what each should show (e.g. `Team=verify`, a tag and a link on both; `Cost center` on the local one only). A file or command source the machine does not have shows nothing: say so.
5. The `develocity.properties` check of `references/develocity-properties.md`, and the release checks of `references/release.md`.
6. The YAML pipelines parse, and every script line is a string: the check of `references/ci-pipelines.md` ("Check the pipelines").

When a step fails, fix the project and run it again. Never pass a real access key on the command line, and never print one: the only key typed is the dummy of `references/build-cache.md`.

Then stop the Gradle daemon (`./gradlew --stop`), and remove the build outputs (`build/`, `.gradle/`, `.kotlin/`, `target/`, `.mvn/.develocity/`, at the root, in the modules, in `buildSrc/` and in `examples/*`).

Then check for sample and template leftovers, now that only the project's own files are left: this finds nothing (except the Develocity URL, when it is the samples' server). Its last two patterns match every template marker (a capitalized word of two letters or more followed by a space or a colon, such as `<With a build cache:>` or `<Both:>`) and the unfilled placeholders that start with a capital letter, such as `<Develocity URL>` or `<CI_VAR>`, without matching Java generics such as `<T extends X>`. Lowercase placeholders such as `<group ID>` are not matched: check the files for them by reading:

```bash
grep -rIl -E 'myorg|CHANGE ME|develocity-samples|<(CI|[A-Z][A-Za-z]+)( [A-Za-z(`<]|:)|<(Organization|Feature|[A-Z_]+_(VAR|ENV))>|<, |< ?or ' <target directory>
```

Then run `git init -b main`, and commit everything with the message `Create the <artifact ID> Develocity convention plugin` (`extension` for Maven, `plugin and extension` for both). Check `git status` is clean and that no build output, `release-notes.md` or credential was committed.

## 8. Hand over

Show the user:

- the project tree, and what each part is for
- the verification results
- the variables to define as CI secrets, and how to keep them to the release pipeline (`references/ci-pipelines.md`): for GitHub Actions, the credential variables as secrets of a `release` environment, created before the first release, with deployment branches limited to the default branch (nothing for GitHub Packages, which any workflow of the repository can publish to); for GitLab CI, protected and masked variables, with only the default branch protected; for Jenkins, the "Username with password" credentials `organization-repository` and `organization-git`, in the folder of a release Pipeline job that builds `main` only, not in the Multibranch Pipeline's
- how to block redeploys of a release version in the publication repository, when it allows them (`references/release.md`)
- the Develocity version the project assumes, and the plugin and extension versions it uses
- the CI providers whose variables the plugin checks: a CI build on any other is treated as local
- the build cache chosen, and what each build must do for it (`references/build-cache.md`): with a cache, `--build-cache` or `org.gradle.caching=true` for Gradle, `clean` on the Maven CI commands, and a CI access key whose user may "Read and write Build Cache data", provided as the `DEVELOCITY_ACCESS_KEY` environment variable: the plugin decides whether to store from that variable only, never from `keys.properties`. The remote cache is the server's built-in one: an organization on Develocity Edge or a Build Cache Node configures it in the plugin itself
- how to push it: create an empty repository in their source control, then `git remote add origin <url>` and `git push -u origin main`
- how to release `1.0.0`: run the release pipeline once the secrets are defined
- what to do in each build of the organization, from the README's usage section

## Rules

The rules of `shared/references/rules.md` hold, and:

- Never push, create a remote repository or publish an artifact: the user does that.
- Never ask for, print or write a credential. The dummy key of the build cache checks is the only key typed.
- Keep the Develocity and Common Custom User Data versions the sample pins, unless the Develocity version input needs older ones (step 1).
