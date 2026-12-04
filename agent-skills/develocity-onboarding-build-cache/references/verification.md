# Verification

The repository is onboarded, so CI usually holds the key already, and the pull request's own CI run
exercises the cache. Two runs of the same job on the same commit prove it: the first stores, the
second loads from the remote cache.

## Run 1: the pull request's first green run

Expect, for each job that builds: the build passes as it did before, and stores to the remote cache
without an error.

| Tool | In the CI log | In the Build Scan |
| --- | --- | --- |
| Gradle | no `Could not store entry` warning, no `The remote build cache was disabled during the build due to errors` | `buildCaches.remote`: `isPushEnabled` true, `isDisabledDueToError` false |
| Maven | no store failure, no `This build will only read from the build cache` | `buildCaches.remote`: `isPushEnabled` true, `isDisabledDueToError` false |
| sbt | no store failure | *Performance > Build cache* in the scan; the API has no sbt endpoint, so the user reads it |
| Bazel | no remote cache error | none needed |

A run whose build fails stores only part of the work: verify on the first green one. When it fails
for a reason outside the change (a flaky test, a lost runner, a failure that is red on the base
branch too), re-run it, after asking.

## Run 2: a re-run

Re-run the same job on the same commit. **Ask the user first**: a re-run shows on the pull request
for its maintainers.

- GitHub: `gh run rerun <run id> --job <job id>`, with the job id from `gh run view <run id> --json jobs`
- GitLab: `glab ci retry <job id>`
- elsewhere: ask the user to re-run it, or wait for the next push to the pull request

Expect hits from the remote cache:

| Tool | In the CI log | In the Build Scan |
| --- | --- | --- |
| Gradle | `<n> actionable tasks: … <m> from cache`, and `FROM-CACHE` tasks with `--console=plain` | tasks with `avoidanceOutcome` `avoided_from_remote_cache` |
| Maven | `Loaded from the build cache, saving …` | goals with `avoidanceOutcome` `avoided_from_remote_cache` |
| sbt | none | *Performance > Build cache* in the scan, read by the user |
| Bazel | `INFO: <n> processes: <m> remote cache hit, …` | none needed |

The log alone cannot tell a remote hit from a local one when the CI restores Gradle's or Maven's
local build cache itself; the Build Scan can.

Find each scan's link in the build log, after `Publishing Build Scan`. Read the scan through a
connected Develocity MCP server, or the Develocity API when this environment already has access to
it: `/api/builds/<id>/gradle-build-cache-performance` or `/maven-build-cache-performance`, fields
`buildCaches.remote`, `taskExecution` or `goalExecution`, and `avoidanceSavingsSummary.remoteBuildCache`.
Otherwise give the user the links and the fields to check, and ask what they show. Never read, ask
for or use a key to get there.

## Reading the results

| Seen | Likely cause | Next |
| --- | --- | --- |
| A `403` on every store | the user whose key CI uses cannot "Read and write Build Cache data" | an administrator grants it |
| A `401`, or the key unused | no key in that job, or none for the cache host (a node on its own host) | the secret's value and the job's environment |
| Push off on CI | `<CI_VAR>` not set in that job, the key not exposed to it, or the key supplied through a keys file on the agent (`~/.gradle/develocity/keys.properties`, `~/.m2/.develocity/keys.properties`), which the gate does not read | the CI condition, the job's environment, how the job gets its key |
| Maven reads but never stores | no `clean` in that command | `references/maven.md` |
| Run 2 loads nothing, with no error | run 1 stored nothing, or the cache keys differ between the runs (an input that changes on every build) | compare the two scans, then the next paragraph |
| Some tasks or goals load, others run | normal: some work is not cacheable, or has inputs that change | the next paragraph |

Fixing cache misses is not this skill's job. Name the tasks or goals that missed. For Gradle and
Maven, point to the
[Develocity Build Caching Optimizer](https://docs.develocity.ai/current/integrations/agentic-ai/skills/develocity-build-caching-optimizer/),
which finds and fixes their cache misses, and the
[Develocity Build Validation Scripts](https://github.com/gradle/develocity-build-validation-scripts).
For sbt and Bazel, naming them is where this skill stops.

## Forks, and secrets that do not reach the pull request

Pull requests from forks get no secrets, so their builds only read: by design. Say so in the pull
request, and verify on the default branch after the merge: its first run stores, the next default
branch or pull request run hits. Offer to check them when the user is back after the merge.

## Reporting

Report hits as confirmed only with run 2's evidence: the tasks or goals loaded from the remote
cache, from the log or the scan. Without it, write "not verified" and why. Savings are not this
skill's claim.
