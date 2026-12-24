# develocity-onboarding-predictive-test-selection

An agent skill, in the [Agent Skills](https://agentskills.io) format, that gets a Gradle or Maven
repository already onboarded to Develocity ready for
[Predictive Test Selection](https://docs.develocity.ai/current/guides/predictive-test-selection/)
(PTS), and opens a pull request that turns PTS on for local builds and pull request builds, on the
unit tests and integration tests the build controls. Tests against external infrastructure always
run.

## Install

Put the skill directory in your agent's skills directory, with the `develocity-onboarding-shared` directory next to it: the skill reads its shared references and scripts from there. The examples use Claude Code's (`~/.claude/skills`); other agents read skills from their own location, see their documentation. To install all the skills at once, see [`../README.md`](../README.md).

From a clone of this repository, symlink both. The links follow the checkout, so pulling updates the skill:

```bash
for name in develocity-onboarding-predictive-test-selection develocity-onboarding-shared; do
  ln -sfn "$(git rev-parse --show-toplevel)/agent-skills/$name" ~/.claude/skills/"$name"
done
```

Without cloning, download just these two directories. Run it again to update; a failed download leaves the installed skill as it was:

```bash
mkdir -p ~/.claude/skills && tmp=$(mktemp -d) && \
  curl -fsSL https://codeload.github.com/gradle/develocity-build-config-samples/tar.gz/main \
  | tar -xz -C "$tmp" --strip-components=2 \
    develocity-build-config-samples-main/agent-skills/develocity-onboarding-predictive-test-selection \
    develocity-build-config-samples-main/agent-skills/develocity-onboarding-shared && \
  for name in develocity-onboarding-predictive-test-selection develocity-onboarding-shared; do
    rm -rf ~/.claude/skills/"$name" && mv "$tmp/$name" ~/.claude/skills/
  done && rmdir "$tmp"
```

## Use

From the repository, ask your agent:

```
Is this repository ready for Predictive Test Selection?
```

That runs **simulate**, the default. Then:

```
Turn on Predictive Test Selection for this repository
```

That runs **enforce**. Agents with slash commands can also call it by name, e.g.
`/develocity-onboarding-predictive-test-selection` in Claude Code.

| Input | Default |
| --- | --- |
| Repository | the current directory; a Git URL clones to a scratch dir |
| Mode | `simulate`; `enforce` when you ask to enable PTS |
| Test tasks or goals in scope | every supported one, which you confirm |
| Tracking reference | none; an issue or JIRA URL, for targets whose PR template demands one |

The server URL comes from the repository's Develocity configuration.

## What you get

**simulate** changes nothing about which tests run. It:

- lists every test task or goal, its test framework and engines, and whether PTS can run on it
- sorts them by what the tests talk to, for you to confirm: unit tests and integration tests the
  build controls (Testcontainers, an embedded database, a mock server) get PTS; tests against
  external infrastructure (live servers, shared databases, end-to-end suites) always run, as a task
  left out or as must-run classes
- fixes what blocks PTS, in a pull request: a test engine missing for JUnit 4 or TestNG, the Cucumber
  Companion, file fingerprint capture turned off, a plugin or extension too old
- asks the server, with a dry run that publishes nothing, and reads the Simulator's numbers for the
  last 28 days: how much PTS will skip for each task, which tasks have too little history to select
  much yet (every class needs 50 executions, failing or not), and where it would have missed failures

**enforce** opens a pull request that turns PTS on for every task the build controls, including those
with little history yet, and records which tests always run and why:

| Builds | PTS |
| --- | --- |
| local | on |
| pull request jobs | on, through `-PptsOnCi` (Gradle) or `-DptsEnabled=true` (Maven); off where a coverage gate runs, unless the gate moves |
| main branch, merge queue, nightly, release, deploy | off: they run every test and fill the build cache |
| any build with `-Dpts.enabled=false` | off |

| Tool | Files |
| --- | --- |
| Gradle | `settings.gradle(.kts)`, or the convention plugin that configures tests; the CI pipeline |
| Maven | the POM that configures Surefire (and Failsafe); the CI pipeline |

## Access keys

The skill never asks for, prints or stores a key. The build tool and the Simulator script use your
own key for the server: `DEVELOCITY_ACCESS_KEY`, or the one in `~/.gradle/develocity/keys.properties`
or `~/.m2/.develocity/keys.properties`. The skill needs it with the **Access build data via the API**
permission, and stops at the start without it, saying what to set up. Reading the Simulator also
needs the **View Build Scans** permission; CI's key needs **Use Predictive Test Selection** once PTS is on, or pull request builds
run every test, and so do developers' own keys (or anonymous access), or local builds run every test.

## Before you start

- The server's license must enable the PTS Simulator or PTS. Ask your Develocity administrator or
  your Solutions Engineer.
- CI must publish Build Scans for the test tasks, with file fingerprints on. The Simulator needs at
  least two weeks of them; eight gives a well-trained model.

Onboarding a repository to Develocity first is the job of
[`develocity-onboarding`](../develocity-onboarding).
