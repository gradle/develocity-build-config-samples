# develocity-onboarding-test-distribution

An agent skill, in the [Agent Skills](https://agentskills.io) format, that enables
[Test Distribution](https://docs.develocity.ai/test-distribution/) on a Gradle or Maven project
already connected to Develocity, and opens a pull request. It is meant to be run by the project's team on its own.

## Install

Put the skill directory in your agent's skills directory, with the `develocity-onboarding-shared` directory next to it: the skill reads its shared references and scripts from there. The examples use Claude Code's (`~/.claude/skills`); other agents read skills from their own location, see their documentation. To install all the skills at once, see [`../README.md`](../README.md).

From a clone of this repository, symlink both. The links follow the checkout, so pulling updates the skill:

```bash
for name in develocity-onboarding-test-distribution develocity-onboarding-shared; do
  ln -sfn "$(git rev-parse --show-toplevel)/agent-skills/$name" ~/.claude/skills/"$name"
done
```

Without cloning, download just these two directories. Run it again to update; a failed download leaves the installed skill as it was:

```bash
mkdir -p ~/.claude/skills && tmp=$(mktemp -d) && \
  curl -fsSL https://codeload.github.com/gradle/develocity-build-config-samples/tar.gz/main \
  | tar -xz -C "$tmp" --strip-components=2 \
    develocity-build-config-samples-main/agent-skills/develocity-onboarding-test-distribution \
    develocity-build-config-samples-main/agent-skills/develocity-onboarding-shared && \
  for name in develocity-onboarding-test-distribution develocity-onboarding-shared; do
    rm -rf ~/.claude/skills/"$name" && mv "$tmp/$name" ~/.claude/skills/
  done && rmdir "$tmp"
```

## Use

```
Enable Test Distribution on this project
```

With inputs:

```
Enable Test Distribution on https://github.com/acme/widget, only on CI, with at most 4 remote executors and os=linux as a requirement
```

## Inputs

All optional. Before any edit, the skill asks you to commit or stash uncommitted changes to tracked files (non-interactive, it stops). It shows a short summary of the values it will use and lets you change them before Test Distribution is enabled. Once the iterations start, it runs them without asking, so you do not have to wait for questions during the long part. With `Interactive: no` (non-interactive), it never asks: it shows the values, goes on, and stops before pushing anything.

The inputs, their defaults and examples are listed in [`SKILL.md`](SKILL.md#inputs).

## Process

1. Check the requirements, among them access to the Develocity API: your access key for the server, with the "Access build data via the API" permission. Without it, the skill stops and says what to set up. Then upgrade the Develocity plugin or extension to the latest version compatible with the server
2. Run the verification build as a baseline. When tests fail or do not run, you fix them, or verification is skipped. When the baseline's Build Scan or test performance cannot be read from the server, the skill stops. When a later verification build cannot be read, the tasks of its iteration are left out and the iterations stop. Without a baseline, the tasks fall back to the Tasks input, else all test tasks
3. Show the inputs and the tasks in scope, and let you change them or stop (the last question before the pull request)
4. Iterate on the tasks, `<TASKS_TO_INTEGRATE_PER_ITERATION>` at a time, up to `<MAX_ITERATIONS>`. Each iteration:
   - shows its tasks and goes on without asking
   - enables Test Distribution on them
   - runs the verification build preferring agents for the tests (until the pull request), fixes failing tests or makes them `localOnly`, and compares each task that ran on agents to the baseline. A task less than 5% faster than the baseline, or an iteration running over 3 times the baseline plus the time TD may wait for an agent on each task with TD (`waitTimeout`, 30 seconds by default), is reverted and the iterations stop. If no agent can run the tests of an iteration, the time check is skipped from then on, but the tests still run with Test Distribution on local executors
   - shows the results so far: status, wall clock time, difference with the baseline and the time TD reports it saved

When nothing is left to change, no task kept Test Distribution and the plugin or extension was not upgraded, the skill says so and prepares no pull request.

With verification skipped, no test runs, only a load check: a single iteration enables Test Distribution on the Tasks input, else all test tasks.

## Output

A pull request to review, with:

- the Test Distribution configuration of the selected tasks
- the JUnit Platform setup, when missing
- the Develocity plugin or extension upgrade, when not the latest
- fixes or `localOnly` entries for test classes that would not run remotely

## Next steps

Listed in the pull request:

- when tests did not run on agents, or verification was skipped: create an access key for a user with the "Use Test Distribution" permission, and make sure an agent with the required capabilities is running
- when tasks are left: run the skill again, with them as the Tasks input
