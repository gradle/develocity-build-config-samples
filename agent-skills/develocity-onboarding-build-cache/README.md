# develocity-onboarding-build-cache

An agent skill, in the [Agent Skills](https://agentskills.io) format, that opens a pull request to
turn on the [Develocity Build Cache](https://docs.develocity.ai/current/using-develocity/build-cache/)
for a repository that is already onboarded to Develocity. It reuses the server and CI check the
Develocity configuration already has, lets CI write to the remote cache, checks the configuration
locally, opens the pull request, follows its checks, and confirms from CI and Build Scans that the
remote cache is filled and hit. On a repository whose cache is already on, it reviews the setup.

Gradle (Groovy and Kotlin DSL), Maven, sbt, Bazel. npm has no build cache.

A repository that does not publish Build Scans yet starts with
[`develocity-onboarding`](../develocity-onboarding), which leaves the cache off. Both can go into
one pull request: run this skill on the onboarding branch before it is pushed.

## Install

Put the skill directory in your agent's skills directory, with the `develocity-onboarding-shared` directory next to it: the skill reads its shared references and scripts from there. The examples use Claude Code's (`~/.claude/skills`); other agents read skills from their own location, see their documentation. To install all the skills at once, see [`../README.md`](../README.md).

From a clone of this repository, symlink both. The links follow the checkout, so pulling updates the skill:

```bash
for name in develocity-onboarding-build-cache develocity-onboarding-shared; do
  ln -sfn "$(git rev-parse --show-toplevel)/agent-skills/$name" ~/.claude/skills/"$name"
done
```

Without cloning, download just these two directories. Run it again to update; a failed download leaves the installed skill as it was:

```bash
mkdir -p ~/.claude/skills && tmp=$(mktemp -d) && \
  curl -fsSL https://codeload.github.com/gradle/develocity-build-config-samples/tar.gz/main \
  | tar -xz -C "$tmp" --strip-components=2 \
    develocity-build-config-samples-main/agent-skills/develocity-onboarding-build-cache \
    develocity-build-config-samples-main/agent-skills/develocity-onboarding-shared && \
  for name in develocity-onboarding-build-cache develocity-onboarding-shared; do
    rm -rf ~/.claude/skills/"$name" && mv "$tmp/$name" ~/.claude/skills/
  done && rmdir "$tmp"
```

## Use

Ask your agent, from the repository's checkout:

```
Turn on the Develocity build cache for this repository
```

Or from anywhere, with a repository URL, which it clones into a scratch directory:

```
Enable the Develocity remote build cache for https://github.com/acme/widget
```

Agents with slash commands can also call it by name, e.g. `/develocity-onboarding-build-cache` in
Claude Code.

The skill never asks for an access key: CI already has the one onboarding set up.

| Input | Default |
| --- | --- |
| Repository | the current directory; a Git URL clones to a scratch dir |
| Remote cache | the server's built-in cache; or Develocity Edge, through Edge discovery |
| Local builds (Gradle) | no: Gradle builds use the cache on CI only |
| CI condition | the one the Develocity configuration already uses |
| Tracking reference | none; an issue or JIRA URL, for targets whose PR template demands one |
| Interactive | yes; `no` never asks, and stops at a local commit without pushing |

## What you get

| Tool | Changes |
| --- | --- |
| Gradle | the remote cache in `settings.gradle(.kts)`; `--build-cache` on the CI commands, or `org.gradle.caching=true` in `gradle.properties` |
| Maven | the build cache in `.mvn/develocity.xml`; `clean` on the CI commands |
| sbt | the build cache in `build.sbt` |
| Bazel | a `remote-cache` config in `.bazelrc`; the cache flags in the CI script's key check |

The rules are the same for every tool:

- **Reading** from the remote cache is on for every build that uses the cache. Bazel is the
  exception: it fails on an unreachable or unauthenticated cache, so there the cache is on only
  with a key.
- **Writing** needs CI *and* a non-empty `DEVELOCITY_ACCESS_KEY`, so forks and local builds only
  read. CI is recognised through the provider's own environment variable (`GITHUB_ACTIONS`,
  `JENKINS_URL`, …) rather than the generic `CI`, which several providers do not set.
- **Gradle uses the cache on CI first**, as Develocity's rollout guidance suggests. Local builds
  follow when you choose, with `org.gradle.caching=true`. Maven and sbt use it for every build.
- **Release, publish and deploy commands** get nothing added. The pull request names each one and
  whether it still uses the cache, which it does wherever the cache is on for every build, and the
  skill offers to keep it off.

The skill stops and asks rather than replace another remote cache, or a cache someone turned off
outside the Develocity configuration.

## Before merging

The user whose access key CI uses must be allowed to "Read and write Build Cache data". Without it,
every store is refused with a `403` and the remote cache stays empty. The pull request lists this,
and anything else the skill could not confirm.

## After the PR

The skill re-runs a CI job, after asking, to confirm the second run loads from the remote cache.
For a pull request from a fork, which gets no secrets, that happens on the default branch after
the merge. Fixing the cache misses that remain is out of scope: for Gradle and Maven, that is the
job of the
[Develocity Build Caching Optimizer](https://docs.develocity.ai/current/integrations/agentic-ai/skills/develocity-build-caching-optimizer/)
and the
[Develocity Build Validation Scripts](https://github.com/gradle/develocity-build-validation-scripts).
