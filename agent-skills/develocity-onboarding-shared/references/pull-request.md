# Pull request

The skill gives the branch name, the title and the description; this file says how to open the pull request.

## Before writing

Read the target's own rules first, with the documents they point to: `.github/pull_request_template.md`, `.github/PULL_REQUEST_TEMPLATE/`, `CONTRIBUTING.md`, `AI_POLICY.md`, `AGENTS.md` and `CLAUDE.md`. The template is the least of them: `CONTRIBUTING.md` is usually where the binding requirement lives, e.g. a tracker the template never mentions, a branch named after the issue key, a DCO sign-off (`git commit -s`) or a commit trailer. Follow all of them.

**The title is often linted.** Look for a workflow that reads `github.event.pull_request.title` (`pr-title-check.yml`, `lint-pr.yml`, or a step using `amannn/action-semantic-pull-request`) and take the rule from its configuration rather than from the template's examples: the regex it greps, or its `types`, `scopes` and `requireScope` inputs. A title that fails the check is a red pull request on arrival. The skill's title, also the commit subject, is adapted to that rule.

**If the project has an AI policy, follow it.** State plainly what was used and what it did. Where the policy asks for something that cannot be produced here, e.g. an independent review or a signed declaration, write that it was not done instead of ticking the box. Every checklist item is either answered truthfully or left unticked with the reason beside it.

**Tracking reference.** If the template or the contributing guide requires a linked issue or ticket, use the tracking reference input. When none was given, offer to file one: show its exact title and body, and let the user create it as written, edit it first, or give an existing reference instead; non-interactive, file nothing and say in the description that a reference is required. Cite a given reference where the template asks for it, else in the description; for a GitHub issue, with a closing keyword: `Fixes #123`.

## Branch and commit

Never commit on the default or integration branch. Use the repository's branch naming, else the skill's default branch name when it gives one; do not carry over conventions from elsewhere. Commit only the files the skill changed, and check `git status` before staging.

## Description

Keep it short, in the skill's format: what changed, what changes for the people building the project, what was checked and how, and what the reviewer still has to do. Write what actually ran and what it showed, a check that could not run included. Add anything that was guessed, and nothing else.

## Open it

Without push access, fork the repository and open the pull request from the fork.

Then stop and confirm before anything leaves the machine: show the user the diff, the branch, the target (upstream or fork), the title and the description, and wait. Fork, push and create the pull request only on their go-ahead: a pushed branch and an opened pull request are visible to the target's maintainers and cannot be taken back quietly. Apply any edits they ask for and show the result again.

Non-interactive: commit on a new local branch, with the title as the commit subject and the description as its body. Show the diff, branch, title and description, then stop: push nothing, fork nothing and create no pull request or issue.

Then follow the checks (`checks.md`).
