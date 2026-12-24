# develocity-onboarding-convention-plugin

An agent skill, in the [Agent Skills](https://agentskills.io) format, that creates an organization's Develocity convention Gradle plugin, Maven extension, or both. Every build of the organization applies it, instead of carrying its own copy of the Develocity configuration.

The result is a standalone project, with publishing, versioning, release notes, build and release pipelines and a README, committed in a new local Git repository, ready to push to the organization's source control.

## Install

Put the skill directory in your agent's skills directory, with the `develocity-onboarding-shared` directory next to it: the skill reads its shared references and scripts from there. The examples use Claude Code's (`~/.claude/skills`); other agents read skills from their own location, see their documentation. To install all the skills at once, see [`../README.md`](../README.md).

From a clone of this repository, symlink both. The links follow the checkout, so pulling updates the skill:

```bash
for name in develocity-onboarding-convention-plugin develocity-onboarding-shared; do
  ln -sfn "$(git rev-parse --show-toplevel)/agent-skills/$name" ~/.claude/skills/"$name"
done
```

Without cloning, download just these two directories. Run it again to update; a failed download leaves the installed skill as it was:

```bash
mkdir -p ~/.claude/skills && tmp=$(mktemp -d) && \
  curl -fsSL https://codeload.github.com/gradle/develocity-build-config-samples/tar.gz/main \
  | tar -xz -C "$tmp" --strip-components=2 \
    develocity-build-config-samples-main/agent-skills/develocity-onboarding-convention-plugin \
    develocity-build-config-samples-main/agent-skills/develocity-onboarding-shared && \
  for name in develocity-onboarding-convention-plugin develocity-onboarding-shared; do
    rm -rf ~/.claude/skills/"$name" && mv "$tmp/$name" ~/.claude/skills/
  done && rmdir "$tmp"
```

## Use

```
Create a Develocity convention plugin for Acme
```

With inputs:

```
Create a Develocity convention plugin and extension for Gradle and Maven, group com.acme, artifact acme-develocity-conventions,
server https://develocity.acme.com, GitHub Actions, published to https://repo.acme.com/releases with ACME_REPO_USERNAME and ACME_REPO_PASSWORD
```

## Inputs

The skill asks for each one that was not given. With `Interactive: no` (non-interactive), it uses the defaults below, and stops and lists the missing inputs only when one without a default is missing: extra Build Scan data defaults to none, and the build cache to off.

| Input                  | Default                            | Example                                     |
| ---------------------- | ---------------------------------- | ------------------------------------------- |
| Build tools            | asked                              | Gradle, Maven, or both                      |
| Group ID               | asked                              | `com.acme`                                  |
| Artifact ID            | asked                              | `acme-develocity-conventions`               |
| Develocity URL         | asked                              | `https://develocity.acme.com`               |
| Develocity version     | the server's, from the API check   | `2025.3`, for a self-hosted server          |
| CI provider            | asked                              | GitHub Actions, GitLab CI, Jenkins          |
| CI variable            | one per CI provider the organization's builds run on (the CI provider's, non-interactive) | `GITHUB_ACTIONS`, `JENKINS_URL` |
| Extra Build Scan data  | asked (none, non-interactive)      | the team, from `ACME_TEAM`                  |
| Build cache            | asked, off pre-selected (off, non-interactive) | off, CI only, or CI and local builds |
| Publication repository | asked                              | `https://repo.acme.com/releases`            |
| Credential variables   | asked                              | `ACME_REPO_USERNAME`, `ACME_REPO_PASSWORD`  |
| Repository mirrors     | the public repositories            | the organization's mirror of Maven Central  |
| Target directory       | `./<artifact ID>`                  | a path                                      |
| Scratch directory      | a new temporary directory          | a path, for the sample and the verification |
| Anonymous Build Scans  | no: publishing needs an access key | yes, when the server allows it              |
| Interactive            | yes                                | no                                          |

The skill never asks for a credential or an access key: the project only names the variables that hold them. It checks at the start that your own access key for the server can access build data via the API (the "Access build data via the API" permission), and stops otherwise, saying what to set up.

## Process

1. Collect the inputs
2. Fetch the `convention-develocity-*` sample from this repository's `main`
3. Name and configure it: IDs, Java package, server, CI detection, the build cache (off by default, like the Develocity onboarding: Build Scans only), and an optional `develocity.properties` with which a build adds tags, sets its Develocity project or turns the caches off
4. Add the extra Build Scan data
5. Add publishing, the version `1.0.0`, `CHANGELOG.md` and `release.sh`
6. Add the build and release pipelines, and the README
7. Build it, publish it to a scratch local repository, run the example builds the local way and the CI way, and read the build cache configuration they resolved
8. Commit it in a new Git repository, and explain how to push and release it

## Output

| Build tools | Sample                                                       | Artifacts                                                 |
| ----------- | ------------------------------------------------------------ | --------------------------------------------------------- |
| Gradle      | `convention-develocity-gradle-plugin` (Gradle 5.0 and newer) | the plugin, and its plugin marker                         |
| Maven       | `convention-develocity-maven-extension`                      | the extension                                             |
| Both        | `convention-develocity-shared`                               | a common module, the plugin and its marker, the extension |

| CI provider        | Pipelines                                |
| ------------------ | ---------------------------------------- |
| GitHub Actions     | build, and release with a GitHub release |
| GitLab CI, Jenkins | build, and release, not tested yet       |
| Others             | the commands, in the project README      |
