# Develocity

API: https://docs.develocity.ai/current/reference/develocity-api/openapi-spec/

## Call the API

Make every call as `shared/references/develocity-api.md` says, with the server URL of the project's configuration. The script retries a 5xx, a 429 or no answer; SKILL.md says what follows a call that still fails.

The test performance endpoints answer 503 until the Build Scan is processed, which can take a while after the build: add `availabilityWaitTimeoutSecs=120` to their query. The script retries a 503 up to 3 times.

## Find a build

A verification build is found by its tag, unique to the build: call `/api/builds` with `query=tag:<tag>`, `reverse=true`, `maxBuilds=1` and `models=<gradle | maven>-attributes`.

The build's `id` is the Build Scan ID. Its `models.<gradleAttributes | mavenAttributes>.model` has `hasFailed` and `buildDuration` (milliseconds). The build shows up once the Build Scan is processed: when the list is empty, wait 30 seconds and call again, up to 12 times, then say the build could not be found (SKILL.md says what follows). Without `reverse=true`, the query waits for builds received after the call instead of listing the existing ones.

## Inspect the TD agent configuration

Needs admin access: tell the user first.

1. List the agent pools: `GET /api/test-distribution/agent-pools`.
2. Read the status of each: `GET /api/test-distribution/agent-pools/{poolId}/status`.
3. Check that a pool has capacity, `maximumSize > 0` in the list, and the capabilities the tasks require: the requirements input, plus the `jdk=<major>` requirement TD adds implicitly, with the Java major version the tests run on (e.g. a pool of `jdk=17` agents does not take Java 21 tests). A pool can also be restricted to some project groups: when it is, say that the project must belong to one. With `connectedAgents` 0 in its status, `minimumSize` tells why: 0, the pool scaled to zero and starts agents on demand, so it serves the tasks; above 0, its agents are down, so it serves none. Every pool with capacity down is no agent; only the pools with a task's requirements down, while another is up, is agents down for that task (SKILL.md 5.3.2). Tell the user if agents should be provisioned or started.

If access is rejected, skip the check and say so.
