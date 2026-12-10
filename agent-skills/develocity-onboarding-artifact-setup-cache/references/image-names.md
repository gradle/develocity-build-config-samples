# Image names

An image is the Edge's list of what one job restores, and its name decides which runs share it. Too
broad, and different jobs overwrite each other's image; too narrow, and every run starts cold. A
good name holds the project, the job, the branch, the operating system and the architecture, and
nothing that changes from run to run (no run number, commit SHA or timestamp).

`restore` takes several `--image-name` options and tries them in order: the first is the job's own
image, the rest are fallbacks, typically the pull request's target branch or the default branch, so
a new branch starts from a warm image. `store` takes exactly one `--image-name`, the job's own;
passing more makes it fail.

## Generated names

With no name given, CLI 1.11.0 and later generate a correct name and fallback on these providers.
Use them: give no names, unless a matrix needs them (below).

| Provider | Generated from | Fallback |
| --- | --- | --- |
| GitHub Actions (the Action 1.3.0 or later runs CLI 1.11.0) | repository ID, workflow, job, ref, runner OS and architecture | the pull request's base branch, else the default branch |
| GitLab CI/CD | project, job, branch, runner architecture | the merge request's target branch, else the default branch |
| Jenkins | `JOB_NAME`, `BRANCH_NAME`, `CHANGE_ID`; a multibranch pipeline's project, not the branch job | the change request's target; the plugin sets it, the CLI flow sets `DEVELOCITY_ARTIFACT_CACHE_BRANCH_NAME` and `DEVELOCITY_ARTIFACT_CACHE_BASE_BRANCH_NAME` itself (`generic-ci.md`) |

The Configuring GitHub Actions and Configuring Jenkins pages list the variables; the Release History
entry of 1.11.0 describes the GitLab and Jenkins changes. Every other provider gets **explicit
names** (below).

## CLI versions before 1.11.0

Before 1.11.0, generated names leave the repository out on GitHub Actions, name GitLab images after
the pipeline instead of the job, and name a Jenkins multibranch branch build after the branch job, so
its fallback never matches. **Raise the CLI to 1.11.0 or later rather than work around it**: on the
Action, use `v1` (1.3.0 or later) and no `cli-version`; on Jenkins, set `cliVersion` (`jenkins.md`);
in the CLI flow, `AC_CLI_VERSION`. The first build after the change starts cold once; say so in the
pull request.

Only where the user keeps an older version, give explicit names of the full shape (below), with a
one-line comment in the pipeline saying they can go once the CLI is 1.11.0 or later. On GitHub
Actions:

```yaml
          image-names: |
            ${{ github.repository_id }}~${{ github.workflow }}~${{ github.job }}~${{ github.ref }}~${{ runner.os }}~${{ runner.arch }}
            ${{ github.repository_id }}~${{ github.workflow }}~${{ github.job }}~refs/heads/${{ github.base_ref || github.event.repository.default_branch }}~${{ runner.os }}~${{ runner.arch }}
```

## Explicit names

For a provider without generated names, build the names from its variables (`generic-ci.md` lists
the branch variables per provider) and pass them on both commands:

```sh
AC_IMAGE="<project>~<job>~${branch}~$(uname -s)~$(uname -m)"
AC_FALLBACK="<project>~<job>~${target_branch:-<default branch>}~$(uname -s)~$(uname -m)"
artifact_cache restore --image-name="$AC_IMAGE" --image-name="$AC_FALLBACK" <flags>
artifact_cache store --image-name="$AC_IMAGE" <flags>
```

- **project**: the repository's slug, as a literal; the pipeline file lives in that repository.
  Without it, repositories on one Edge share images.
- **job**: the job or step name as the pipeline declares it, as a literal, plus the matrix values.
- **branch**: the branch being built; on a pull request build, something unique to that pull request
  (its source branch or its number). A provider variable that is empty on some events (tag builds)
  makes the name collide: fall back to a literal such as `tag`.
- **fallback branch**: the pull request's target when the provider exposes it, else the default
  branch as a literal.
- **os, arch**: `$(uname -s)` and `$(uname -m)`, or the provider's agent variables.

Names with characters outside `A-Z`, `a-z`, `0-9` and `_` are stored in a compact form, so the logs
show them transformed. Echo both names in the job log, so the first run shows what they resolved to.

## Matrix jobs

Generated names separate jobs, operating systems and architectures, but not other matrix axes: jobs
that differ only in a Java, Gradle, Node or dependency version share one image and overwrite each
other's content. Give an axis that changes what the job downloads, or the Gradle version it runs, its
own segment; when unsure, separate it (sharing costs overwrites, separating costs one cold image per
value).

An explicit name replaces the generated fallback too, so write the fallback with the same segment.
On GitHub Actions:

```yaml
          image-names: |
            ${{ github.repository_id }}~${{ github.workflow }}~${{ github.job }}~node-${{ matrix.node }}~${{ github.ref }}~${{ runner.os }}~${{ runner.arch }}
            ${{ github.repository_id }}~${{ github.workflow }}~${{ github.job }}~node-${{ matrix.node }}~refs/heads/${{ github.base_ref || github.event.repository.default_branch }}~${{ runner.os }}~${{ runner.arch }}
```

GitLab's `CI_JOB_NAME` already includes `parallel:matrix` values. Jenkins' declarative `matrix` does
not: add the axis values to both `imageNames`. Several Jenkins stages wrapped in the plugin's step
share one image unless each gets `imageNames` with `env.STAGE_NAME`.

## Reviewing existing names

For wiring that is already there (step 5 of `SKILL.md`), check each job's names:

- **Workaround names on CLI 1.11.0 or later**: they work; propose removing them only together with
  a CLI raise, since the generated name starts cold once.
- **No names, CLI below 1.11.0**, on GitHub Actions, GitLab or a Jenkins multibranch pipeline: raise
  the CLI.
- **Explicit names without a project segment** (`ccud-gradle-${{ matrix.gradle-version }}`, `build`):
  repositories on the same Edge can share them. Replace them with the full shape, keeping any matrix
  segment they had.
- **A matrix job whose names lack an axis** that changes its downloads: add the segment.
- **A primary name without a fallback**: add the fallback, or a new branch starts cold.

A renamed image starts cold once; say so in the pull request.
