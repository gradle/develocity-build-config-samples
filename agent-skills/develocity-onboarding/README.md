# develocity-onboarding

An agent skill, in the [Agent Skills](https://agentskills.io) format, that opens a pull request to
onboard a repository to Develocity Build Scans. It detects the build tool, adapts the official
configuration sample, wires the access key into CI, checks the build still loads, opens the pull
request and follows its checks.

The build cache stays off. Once Build Scans arrive,
[`develocity-onboarding-build-cache`](../develocity-onboarding-build-cache) turns it on in a second
pull request, or in the same one when run on the onboarding branch before it is pushed.

Maven, Gradle (Groovy and Kotlin DSL), npm, sbt, Bazel.

## Install

Put the skill directory in your agent's skills directory, with the `develocity-onboarding-shared` directory next to it: the skill reads its shared references and scripts from there. The examples use Claude Code's (`~/.claude/skills`); other agents read skills from their own location, see their documentation. To install all the skills at once, see [`../README.md`](../README.md).

From a clone of this repository, symlink both. The links follow the checkout, so pulling updates the skill:

```bash
for name in develocity-onboarding develocity-onboarding-shared; do
  ln -sfn "$(git rev-parse --show-toplevel)/agent-skills/$name" ~/.claude/skills/"$name"
done
```

Without cloning, download just these two directories. Run it again to update; a failed download leaves the installed skill as it was:

```bash
mkdir -p ~/.claude/skills && tmp=$(mktemp -d) && \
  curl -fsSL https://codeload.github.com/gradle/develocity-build-config-samples/tar.gz/main \
  | tar -xz -C "$tmp" --strip-components=2 \
    develocity-build-config-samples-main/agent-skills/develocity-onboarding \
    develocity-build-config-samples-main/agent-skills/develocity-onboarding-shared && \
  for name in develocity-onboarding develocity-onboarding-shared; do
    rm -rf ~/.claude/skills/"$name" && mv "$tmp/$name" ~/.claude/skills/
  done && rmdir "$tmp"
```

## Use

Ask your agent, from the repository you want to onboard:

```
Onboard this repository to Develocity using https://develocity.example.com
```

Or from anywhere, with a repository URL, which it clones into a scratch directory:

```
Onboard https://github.com/acme/widget to Develocity using https://develocity.example.com
```

Agents with slash commands can also call it by name, e.g. `/develocity-onboarding https://develocity.example.com` in Claude Code.

The skill never asks for an access key and never writes one anywhere.

You can give it the following; anything left out takes the default. The server URL is needed, but
the skill asks for it when it is missing.

| Input | Default |
| --- | --- |
| Develocity server URL | asks the user |
| Repository | the current directory; a Git URL clones to a scratch dir |
| Tracking reference | none; an issue or JIRA URL, for targets whose PR template demands one |
| `allowUntrusted` | left out |
| CI provider | detected |

The `Local build cache` and `Remote build cache` inputs moved to
[`develocity-onboarding-build-cache`](../develocity-onboarding-build-cache), with the cache.

## What you get

| Tool | Files |
| --- | --- |
| Maven | `.mvn/develocity.xml`, `.mvn/extensions.xml`, `.gitignore` |
| Gradle | `settings.gradle(.kts)` (the root `build.gradle(.kts)` on Gradle 5) |
| sbt | `build.sbt`, `project/plugins.sbt` |
| npm | `develocity.config.js`, `package.json`, the lockfile |
| Bazel | `.bazelrc`, `.gitignore` |

plus, when the CI pipeline is defined in the repository being onboarded, the pipeline change that
exposes `DEVELOCITY_ACCESS_KEY` to the build, looked up in the vendor's own documentation at run
time. When the pipeline lives elsewhere (a job configured on the CI server, a shared pipeline
library), the pull request says what to change there instead.

The configuration comes from the
[official samples](https://github.com/gradle/develocity-build-config-samples), fetched when the skill
runs, with versions resolved from Maven Central, the Gradle plugin portal and the npm public registry. Two things
differ from the samples:

- **Builds are recognised as CI through the provider's own environment variable** (`GITHUB_ACTIONS`,
  `JENKINS_URL`, …) rather than the generic `CI`, which several providers do not set.
  `develocity-onboarding-shared/references/ci-providers.md` holds the mapping.
- **The build cache stays off**, where the samples turn it on: for Maven and sbt, whose cache is on
  by default, the configuration turns it off explicitly. A migration from Gradle Enterprise keeps
  the cache the build already had.

The skill stops and asks rather than overwrite a Bazel build that already uses another build event
backend, and migrates a Gradle Enterprise configuration instead of adding a second one.

## After the PR

Add `DEVELOCITY_ACCESS_KEY` as a secret of the CI. Create a key on your Develocity server under
*My settings → Access keys*, with an account allowed to publish Build Scans; the build cache skill
later needs it to write to the build cache too. The secret's value depends on the tool, see its
authentication docs:

- [Gradle](https://docs.develocity.ai/gradle/current/gradle-plugin/#authenticating),
  [Maven](https://docs.develocity.ai/maven/current/maven-extension/#authenticating),
  [sbt](https://docs.develocity.ai/sbt/current/sbt-plugin/#authenticating),
  [npm](https://docs.develocity.ai/npm/current/npm-agent/#authenticating-with-develocity):
  `<server host>=<key>`, e.g. `develocity.example.com=abc123…`
- [Bazel](https://docs.develocity.ai/bazel/current/bazel-config/#authenticating): the key alone

Unless the server allows anonymous publishing, nothing publishes until it exists.

Once Build Scans arrive, [`develocity-onboarding-build-cache`](../develocity-onboarding-build-cache)
turns on the build cache,
[`develocity-onboarding-artifact-setup-cache`](../develocity-onboarding-artifact-setup-cache) turns
on the Develocity Artifact Cache and Setup Cache in the same CI, and
[`develocity-onboarding-predictive-test-selection`](../develocity-onboarding-predictive-test-selection)
turns on Predictive Test Selection.
