# develocity-onboarding-artifact-setup-cache

An agent skill, in the [Agent Skills](https://agentskills.io) format, that opens a pull request to
turn on the [Develocity Artifact Cache and Setup Cache](https://docs.develocity.ai/artifact-cache/)
in CI for a repository that uses Develocity. It finds the CI jobs and the tools
they run, checks the prerequisites, wires the cache into each job, opens the pull request, follows its
checks, and confirms from CI output and Build Scans that the caches are populated and hit.

It supports GitHub Actions (through the official Action), Jenkins Pipelines (through the official
plugin), GitLab CI/CD, and any other CI that runs shell commands. The Artifact Cache covers Gradle,
Maven, npm, pip, Cypress, Playwright, SonarScanner and Docker images; the Setup Cache covers Gradle.

The caches do not need Build Scans: an npm or Docker job is enough. To publish Build Scans too, start
with [`develocity-onboarding`](../develocity-onboarding).

## Install

Put the skill directory in your agent's skills directory, with the `develocity-onboarding-shared` directory next to it: the skill reads its shared references and scripts from there. The examples use Claude Code's (`~/.claude/skills`); other agents read skills from their own location, see their documentation. To install all the skills at once, see [`../README.md`](../README.md).

From a clone of this repository, symlink both. The links follow the checkout, so pulling updates the skill:

```bash
for name in develocity-onboarding-artifact-setup-cache develocity-onboarding-shared; do
  ln -sfn "$(git rev-parse --show-toplevel)/agent-skills/$name" ~/.claude/skills/"$name"
done
```

Without cloning, download just these two directories. Run it again to update; a failed download leaves the installed skill as it was:

```bash
mkdir -p ~/.claude/skills && tmp=$(mktemp -d) && \
  curl -fsSL https://codeload.github.com/gradle/develocity-build-config-samples/tar.gz/main \
  | tar -xz -C "$tmp" --strip-components=2 \
    develocity-build-config-samples-main/agent-skills/develocity-onboarding-artifact-setup-cache \
    develocity-build-config-samples-main/agent-skills/develocity-onboarding-shared && \
  for name in develocity-onboarding-artifact-setup-cache develocity-onboarding-shared; do
    rm -rf ~/.claude/skills/"$name" && mv "$tmp/$name" ~/.claude/skills/
  done && rmdir "$tmp"
```

## Use

Ask your agent, from the repository's checkout:

```
Turn on the Develocity Artifact Cache and Setup Cache in CI for this repository
```

Or from anywhere, with a repository URL, which it clones into a scratch directory, and the Edge:

```
Enable the Develocity Artifact Cache for https://github.com/acme/widget, using the Edge at https://edge.example.com
```

Agents with slash commands can also call it by name, e.g. `/develocity-onboarding-artifact-setup-cache` in
Claude Code.

The skill never asks for an access key: it routes the one CI already has from onboarding, or asks in
the pull request for one to be added.

| Input | Default |
| --- | --- |
| Repository | the current directory; a Git URL clones to a scratch dir |
| Pull request target | the repository and its default branch |
| Edge | asks: a dedicated Edge, Develocity's built-in Edge, or Edge discovery (access key with the GitHub Action or Jenkins plugin only) |
| Artifact Cache | enabled |
| Setup Cache | enabled |
| Docker images | asks when a job uses Docker |
| Jobs | recommended from the CI configuration, confirmed by you |
| Tracking reference | none; an issue or JIRA URL, for targets whose PR template demands one |

## Before you start

These live on the Develocity side, and the skill cannot set them up. It asks about each, and the pull
request lists any that are not confirmed:

- Develocity 2026.3.0 or later, and a Develocity Edge 2.3.0 or later in the same network or
  availability zone as the CI runners
- the `Artifact Cache` and `Setup Cache` entitlements on the license
- a CI credential, an access key whose user may read and write Build Cache data or a workload
  identity rule that grants it, and, with project-level access control, **Allow data without an
  associated project** enabled
- Java 21 where the CLI runs: in a job's container image (`node`, `python`, `docker`), the skill
  offers to install it
- an Edge maximum artifact size of about 1 GiB when jobs use Playwright, Cypress, Docker or
  Gradle-provisioned JDKs
- on Jenkins, the Develocity Artifact Cache plugin, installed from its `.hpi` by an administrator

See the [System Requirements](https://docs.develocity.ai/artifact-cache/current/reference/requirements/)
for the full list.

## What you get

| CI | Change |
| --- | --- |
| GitHub Actions | a `gradle/develocity-artifact-cache-github-action` step in each chosen job |
| Jenkins Pipeline | the build steps wrapped in `withDevelocityArtifactCache` |
| GitLab CI/CD | the CLI downloaded from the Edge, `restore` in `before_script`, `store` in `after_script` on success, as in the samples' `.gitlab-ci.yml` |
| Any other CI (TeamCity, Bamboo, CircleCI, Azure Pipelines, Buildkite, Bitbucket, Travis CI, Bitrise, CodeBuild, Cloud Build, Drone, ...), Jenkins Freestyle | the same CLI calls in the job's shell, with explicit image names and the provider's success-only hook |

plus the removal of the CI's own caching of the directories the CLI now covers (each named in the
pull request), the image names the CLI version needs, and any build-side change the cache values in
Build Scans depend on: the Common Custom User Data Maven extension for Maven builds.

The wiring follows the samples in this repository (`artifact-setup-cache-gradle`,
`artifact-cache-maven`, `artifact-cache-npm`, `artifact-cache-docker`), fetched when the skill runs.
It reuses the credential CI already has for Develocity: the access key secret, or workload identity
with the audience the workflow already requests. Where CI has none, the pull request asks for one,
preferring workload identity.

The skill uses the latest Artifact Cache CLI, 1.11.0 at the time of writing, whose generated image
names are correct on GitHub Actions, GitLab and Jenkins multibranch pipelines. On the Jenkins
plugin, which bundles an older CLI, it pins the version with its checksum. Other CIs get explicit
names, from the provider's branch variables.

On a repository where the cache is already wired, the skill reviews that wiring instead (image names,
a pinned CLI version, Docker layers above the Edge's size limit, conflicting caches) and offers to
fix what it finds, and to extend the cache to the jobs that lack it.

After the pull request opens, the skill watches its checks and, with your go-ahead, re-runs a job
to show the second run restoring what the first one stored: entries and size from CI, and the cache
values from the Build Scan. Pull requests from forks get no secrets on `pull_request` events, so for
those it verifies on the default branch after the merge.
