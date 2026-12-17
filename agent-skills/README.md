# Agent skills

[Agent skills](https://agentskills.io) that onboard a repository to Develocity, one feature each:

| Skill | What it does |
| --- | --- |
| [`develocity-onboarding`](develocity-onboarding) | publishes Build Scans |
| [`develocity-onboarding-build-cache`](develocity-onboarding-build-cache) | turns on the Build Cache |
| [`develocity-onboarding-artifact-setup-cache`](develocity-onboarding-artifact-setup-cache) | turns on the Artifact Cache and Setup Cache in CI |
| [`develocity-onboarding-convention-plugin`](develocity-onboarding-convention-plugin) | creates the organization's convention Gradle plugin and Maven extension |
| [`develocity-onboarding-predictive-test-selection`](develocity-onboarding-predictive-test-selection) | prepares Predictive Test Selection |
| [`develocity-onboarding-test-retry`](develocity-onboarding-test-retry) | enables test retry to detect flaky tests |
| [`develocity-onboarding-test-distribution`](develocity-onboarding-test-distribution) | enables Test Distribution |

They share [`develocity-onboarding-shared`](develocity-onboarding-shared), which must be installed next to them.

## Install

Put the skill directories in your agent's skills directory. The examples use Claude Code's (`~/.claude/skills`); other agents read skills from their own location, see their documentation.

The commands below, and the scripts some skills run, need bash: on Windows, use Git Bash or WSL. In Git Bash, `ln -s` copies instead of linking unless `MSYS=winsymlinks:nativestrict` is set (with Windows Developer Mode on).

All skills, with the shared folder. Run it again to update; a failed download leaves the installed skills as they were:

```bash
mkdir -p ~/.claude/skills && tmp=$(mktemp -d) && \
  curl -fsSL https://codeload.github.com/gradle/develocity-build-config-samples/tar.gz/main \
  | tar -xz -C "$tmp" --strip-components=2 develocity-build-config-samples-main/agent-skills && \
  for dir in "$tmp"/develocity-onboarding*/; do
    name=$(basename "$dir") && rm -rf ~/.claude/skills/"$name" && mv "$dir" ~/.claude/skills/
  done && rm -rf "$tmp"
```

From a clone of this repository, symlink them instead. The links follow the checkout, so pulling updates the skills:

```bash
for dir in "$(git rev-parse --show-toplevel)"/agent-skills/develocity-onboarding*/; do
  ln -sfn "${dir%/}" ~/.claude/skills/"$(basename "$dir")"
done
```

To install a single skill, see its README: its command installs the shared folder too.
