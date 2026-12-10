# The CLI flow, on GitLab and any other CI

For GitLab CI/CD, TeamCity, Bamboo, CircleCI, Azure Pipelines, Buildkite, Bitbucket Pipelines,
Travis CI, Bitrise, GoCD, AWS CodeBuild, Google Cloud Build, Drone, Woodpecker, Semaphore, Tekton,
Harness and any other CI that runs shell commands, and for Jenkins Freestyle jobs and GitHub Actions
where the Action cannot run: download the CLI, restore before the build, store after a successful
one. Nothing here is specific to a build tool: the same steps cache Gradle, Maven, npm, pip,
browsers, SonarScanner and Docker images, whatever the job runs.

## The samples

Each sample's `.gitlab-ci.yml` is the verified shape. Fetch the one for the job's main tool (the
table in `SKILL.md`) and read it:

```
https://raw.githubusercontent.com/gradle/develocity-build-config-samples/main/<sample>/.gitlab-ci.yml
```

It does four things, which carry over to every CI:

1. **Download** the CLI from the Edge, authenticated with the same credential as the cache
   (`GET <edge>/edge/assets/artifact-cache-cli/<version>`, `Authorization: Bearer <key or token>`).
   A failed download removes the partial file and the job runs without the cache.
2. **Wrap the CLI** in a function that returns 0 when the JAR is missing, and passes the key as an
   entry for the Edge host with `--dv-edge`.
3. **Restore** before the build.
4. **Store** after it, only when the job succeeded.

Where a sample is missing, write the same four steps in POSIX `sh`, as below.

## The script

```sh
set +x # Jenkins runs shell steps with -x, which would print the key
AC_EDGE_URL="https://${AC_EDGE_HOST}"
AC_JAR="${AC_JAR:-$HOME/.develocity-artifact-cache-cli-${AC_CLI_VERSION}.jar}"
ac_key=<the key, see *The key* below>

# once per job, before the restore
if [ -n "$ac_key" ] && [ ! -f "$AC_JAR" ]; then
  curl --fail --silent --show-error --location --retry 3 --connect-timeout 5 --max-time 120 \
    --header "Authorization: Bearer ${ac_key}" --output "$AC_JAR.$$" \
    "${AC_EDGE_URL}/edge/assets/artifact-cache-cli/${AC_CLI_VERSION}" \
    && mv "$AC_JAR.$$" "$AC_JAR" \
    || { rm -f "$AC_JAR.$$"; echo "Could not download the Artifact Cache CLI, running without the Artifact Cache"; }
fi

# in every shell that calls the CLI
artifact_cache() {
  if [ -z "$ac_key" ] || [ ! -f "$AC_JAR" ]; then echo "Artifact Cache: no credential or CLI, skipping $1"; return 0; fi
  DEVELOCITY_ACCESS_KEY="${AC_EDGE_HOST}=${ac_key}" "${AC_JAVA:-java}" -jar "$AC_JAR" "$@" --dv-edge="$AC_EDGE_URL" \
    || echo "Artifact Cache: the CLI did not run, continuing without it"
}

artifact_cache restore <flags>
<the build, unchanged>
artifact_cache store <flags>   # only after a successful build, see *Store only on success*
```

- **`AC_EDGE_HOST`**: the Edge from step 3; the server host for the built-in Edge. Edge discovery is
  not available here: the download needs the Edge.
- **`AC_CLI_VERSION`**: the latest release in the Release History. Pin it as a variable, as the
  samples do (`AC_CLI_VERSION: "1.11.0"`); a repository that uses Renovate can track it like the
  samples' `renovate.json5` does.
- **`AC_JAR`**: a path the store step can reach, named after the version so that raising
  `AC_CLI_VERSION` takes effect on a persistent agent. The download goes to a temporary file moved
  into place, so two jobs on one agent never read a partial JAR. The samples put it in the GitLab
  project directory, which `after_script` shares; outside the checkout is safer for builds that check
  for a clean working tree.
- **`AC_JAVA`**: the Java 21 binary, when `java` on the `PATH` is older or missing. The `||` after
  the CLI turns a Java that cannot start it into a warning.
- **The `<flags>`** are the same on both commands: `--disable-artifact-cache`,
  `--disable-setup-cache`, `--no-autodetect=DOCKER`, `--enable-docker-builders`, home overrides.
  `--docker-exclude` matters only to `store`, and `restore` accepts and ignores it. Explicit image
  names (`image-names.md`) differ: `restore` takes the job's name and its fallbacks, `store` only the
  job's own, since a second `--image-name` makes the store fail, which the `||` would hide. Add `--cache-metrics-file="$HOME/ac-<restore|store>.json"` for step 8.
- **Every line degrades.** The download, the key derivation and the CLI call each end in a fallback,
  so the job passes without the cache under `set -e`, which most CIs use.

**Self-hosted CLI.** The Edge serves no checksum: Develocity verifies the JAR before the Edge stores
it, and the download is authenticated. Where the user's security policy requires checking the binary
on the agent, or the Edge is older than 2.3.0, download it from an internal mirror instead and check
it against the release's published `.sha256` (Download the CLI page). Only that check may fail the
job, by design.

## The key

The onboarding secret reaches the build as `DEVELOCITY_ACCESS_KEY=<server host>=<key>`. Derive the
bare key rather than adding a second secret (the samples' `AC_ACCESS_KEY`), with `<server host>`
replaced by the real host, and never print it:

```sh
ac_key=$(printf '%s' "${DEVELOCITY_ACCESS_KEY:-}" | tr ';' '\n' | sed -n 's/^<server host>=//p') || ac_key=
```

- **`set +x` first, always.** Jenkins runs *Execute shell* and Pipeline `sh` steps with `sh -xe`, so
  without it the trace prints the bare key. Masking covers only the whole `host=key` value, never the
  bare key inside it.
- **A bare-key secret** (Bazel's) is the key itself: `ac_key=${DEVELOCITY_ACCESS_KEY:-}`, no `sed`.
- **In every shell that calls the CLI**: the variable does not survive into another shell. GitLab's
  `after_script`, each Jenkins Freestyle *Execute shell* step and each provider step that runs in a
  new container are their own shells.
- **Before anything rewrites `DEVELOCITY_ACCESS_KEY`.** The Develocity GitLab templates exchange it
  for a short-lived server token (Gradle) or reduce it to the server's entry (Maven) inside the
  job's `before_script`. Derive the key before the template's `!reference` line. `after_script`
  starts from the job's original variables, so it can derive again as usual.
- **Mask it** where the provider can: `echo "::add-mask::$ac_key"` on GitHub Actions,
  `echo "##vso[task.setsecret]$ac_key"` on Azure Pipelines.
- **Do not export it.** Pass it to the CLI only, so the build never sees the bare key.
- **No key in CI yet** (step 1, *Neither*): read it from the variable the pull request asks the user
  to add, under *Before merging*. Until it exists, every job skips the cache.

**Workload identity** has no key to derive. Request the CI's OIDC token with the audience the
workload identity rule expects (on GitLab, an `id_tokens` entry on the job), and exchange it for a
two-hour Develocity token at the Edge:

```sh
set +x
ac_key=
if [ -n "${DEVELOCITY_ID_TOKEN:-}" ]; then
  ac_key=$(curl --fail --silent --show-error --max-time 30 --retry 2 -X POST \
    -H "Authorization: Bearer ${DEVELOCITY_ID_TOKEN}" \
    "${AC_EDGE_URL}/api/auth/token?expiresInHours=2") || ac_key=
fi
```

- **The `|| ac_key=` fallback is required**: under `set -e`, a failed request without it fails the
  job instead of leaving `ac_key` empty for the guard.
- **Right before each phase**, restore and store separately: a token taken before a long build can
  expire before the store. On GitLab the `id_tokens` variable is there in `after_script` too.
- If it is not confirmed that the Edge's workload identity rule accepts that CI's tokens, list it
  under *Before merging*.

## Store only on success

The store must not run after a failed build, and its own failure must not fail the job. The simplest
form that works on every CI is the end of the same script that runs the build: under `set -e` a
failed build stops the script before the store. Without `set -e`, chain it:
`<build> && artifact_cache store`.

Where the provider runs the build in its own step, use its success-only hook instead. The table
gives the provider's own ways; confirm each in its documentation at run time.

| Provider | Restore / store | Store only on success | Credential | Branch, and the pull request's target |
| --- | --- | --- | --- | --- |
| GitLab CI/CD | `before_script` / `after_script`, as the samples | `if [ "$CI_JOB_STATUS" = success ]` in `after_script`, which runs after failures and has a 5-minute timeout (`RUNNER_AFTER_SCRIPT_TIMEOUT`) | masked CI/CD variable; `id_tokens` | generated by CLI 1.11.0 |
| Jenkins Freestyle, Pipeline without the plugin | *Execute shell* or `sh` steps before and after the build | a later build step runs only after earlier ones passed | Credentials Binding, Secret text | generated from `JOB_NAME`; set `DEVELOCITY_ARTIFACT_CACHE_BRANCH_NAME=$BRANCH_NAME` and `DEVELOCITY_ARTIFACT_CACHE_BASE_BRANCH_NAME=${CHANGE_TARGET:-<default branch>}`, or literals outside multibranch |
| TeamCity | command-line steps | the store step's *Execute step*: "If all previous steps finished successfully" | password parameter as `env.DEVELOCITY_ACCESS_KEY` | `%teamcity.build.branch%`; `%teamcity.pullRequest.target.branch%` |
| Bamboo | script tasks | a normal task, not a final task (final tasks run after failures) | variable whose name contains `password` or `secret`, read as `$bamboo_<name>` | `$bamboo_planRepository_branchName`; `$bamboo_repository_pr_targetBranch` |
| CircleCI | `run` steps | the default `when: on_success` | project environment variable or context | `$CIRCLE_BRANCH`; no target variable |
| Azure Pipelines | `script` steps | the default `condition: succeeded()` | secret variable, mapped into the step's `env:` (secrets are not exported otherwise) | `$(Build.SourceBranch)`; `$(System.PullRequest.TargetBranch)` |
| Buildkite | the step's `command` lines | end of the same command (Buildkite runs it with `-e`) | agent `environment` hook or a secrets plugin | `$BUILDKITE_BRANCH`; `$BUILDKITE_PULL_REQUEST_BASE_BRANCH`; default `$BUILDKITE_PIPELINE_DEFAULT_BRANCH` |
| Bitbucket Pipelines | `script` lines | end of `script` (`after-script` runs after failures too) | secured repository or workspace variable | `$BITBUCKET_BRANCH` (unset on tag builds); `$BITBUCKET_PR_DESTINATION_BRANCH` |
| Travis CI | `before_script` / `after_success` | `after_success` (the `script` phase continues past a failing command) | encrypted or repository-settings variable | `${TRAVIS_PULL_REQUEST_BRANCH:-$TRAVIS_BRANCH}`; `$TRAVIS_BRANCH` on a pull request |
| Bitrise | Script steps | a step without `is_always_run` | secret environment variable | `$BITRISE_GIT_BRANCH`; `$BITRISEIO_GIT_BRANCH_DEST` |
| GoCD | `exec` tasks | the default `run_if: passed` | secure environment variable | per material; a literal |
| AWS CodeBuild | `pre_build` / `post_build` commands | `if [ "$CODEBUILD_BUILD_SUCCEEDING" = 1 ]` (`post_build` runs after build failures) | `env: secrets-manager` or `parameter-store` | `$CODEBUILD_WEBHOOK_HEAD_REF`; `$CODEBUILD_WEBHOOK_BASE_REF` |
| Google Cloud Build | one step (each step is its own container) | end of the same step | `availableSecrets` and `secretEnv` | `$BRANCH_NAME` or `$_HEAD_BRANCH`; `$_BASE_BRANCH` |
| Drone, Woodpecker | one step (each step is its own container) | end of the same step | `from_secret` | `$DRONE_SOURCE_BRANCH`, `$DRONE_TARGET_BRANCH` (Woodpecker: `$CI_COMMIT_SOURCE_BRANCH`, `$CI_COMMIT_TARGET_BRANCH`) |
| Semaphore | `prologue` / `epilogue` | `epilogue: on_pass` | secrets | `$SEMAPHORE_GIT_PR_BRANCH` or `$SEMAPHORE_GIT_BRANCH`; `$SEMAPHORE_GIT_BRANCH` on a pull request |
| Any other | the build's own script | end of the same script, or the provider's on-success hook | the provider's secret store, as an environment variable | the provider's variables, else literals |

**Containers per step.** Where each step runs in a fresh container (Cloud Build, Drone, Woodpecker,
Tekton, Argo, Concourse), the restore, the build and the store must see the same tool homes and the
same Docker daemon: run all three in one step, or put the homes on the volume the steps share.

## Prerequisites in the job

- **Java 21, `curl`, a POSIX `sh`** where the CLI runs. A job image without Java or `curl` (`node`,
  `python`, `docker`) needs them installed first, after the user agrees (step 5 of `SKILL.md`), as
  the npm and Docker samples do: `apt-get update -qq && apt-get install -y -qq openjdk-21-jre-headless`
  on Debian and Ubuntu images, `apk add --no-cache curl openjdk21-jre-headless` on Alpine. Guard the
  install like the download, so a failed install skips the cache rather than the job. A Windows agent
  without a POSIX `sh` (a Jenkins agent running `bat` steps) cannot run the script: leave the job out
  and say so.
- **Docker**: the CLI reaches the daemon the build uses. With Docker-in-Docker (a `docker:dind`
  service), set the job's `DOCKER_HOST` before the restore, so the CLI sees the same daemon, as the
  Docker sample does; the runner must allow privileged containers. A daemon that starts empty on
  every job is where the cache gains most. Storing many images can outlast GitLab's 5-minute
  `after_script` timeout: raise `RUNNER_AFTER_SCRIPT_TIMEOUT` when it does.
- **Results**: keep the metrics files and the CLI log (`~/.develocity/artifact-cache/` by default)
  as job artifacts, also when the job fails. Where the provider only collects artifacts from the
  checkout, copy them in from a step that also runs after failures. Step 8 reads them.

## Conflicting caches

Where the CLI covers the directory (`SKILL.md` step 5), remove the provider's cache entries whose
paths are a home it covers (`.gradle/`, `.m2/repository/`, `.npm/`, `.cache/pip/`, `~/.sonar`,
browser caches, as the tools' homes or moved into the project), or a directory inside one that holds
what the CLI restores. Keep the variables that point the tools there
(`GRADLE_USER_HOME: $CI_PROJECT_DIR/.gradle`, `npm_config_cache: $CI_PROJECT_DIR/.npm`), pass the
same path as the home override when the CLI cannot detect it, and keep cache entries for anything
else: `node_modules`, Docker layer caches, build outputs.

A Maven repository moved through `MAVEN_OPTS` (`-Dmaven.repo.local=…`) is invisible to the CLI:
pass the same path as `--maven-repository` to both commands.

## Existing CLI wiring

A pipeline that already calls the CLI, or the earlier `artifact-cache.sh` sample script, keeps
working; review it against the list in `SKILL.md` step 5. Offer the shape above as a replacement
only when the review finds something it fixes: no project segment in the names, the raw key passed
on the command line, a store that also runs after failed builds, a download or Java problem that can
fail the job. A script that pins `cli_version` with `cli_sha256` raises both together.
