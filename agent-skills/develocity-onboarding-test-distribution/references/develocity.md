# Develocity

API: https://docs.develocity.ai/current/reference/develocity-api/openapi-spec/

## Call the API

Read data with `GET <server>/api/...` and `Authorization: Bearer <key>`.
Take the key the build already uses: the `DEVELOCITY_ACCESS_KEY` environment variable, else the keys file in `references/<tool>.md`.
Both hold `<host>=<key>` entries, separated by `;` in the variable: send only the key of this server's host.
Never print a key or write it to a file.

Make every API call this way, extracting the key in the same shell command, since variables do not carry over between commands:

- `SERVER`: the Develocity server URL (it can be collected in the console output of a build), `HOST`: its host name
- `KEYS_FILE`: the keys file path from `references/<tool>.md`
- `ENDPOINT`: the path to call, e.g. `/api/builds`; each query parameter goes in a `--data-urlencode` argument, as `maxBuilds=1` below

```
KEY=$(printf '%s' "$DEVELOCITY_ACCESS_KEY" | tr ';' '\n' | awk -v host="$HOST" 'index($0, host "=") == 1 { print substr($0, length(host) + 2); exit }')
[ -n "$KEY" ] || KEY=$(awk -v host="$HOST" 'index($0, host "=") == 1 { print substr($0, length(host) + 2); exit }' "$KEYS_FILE")
printf 'Authorization: Bearer %s\n' "$KEY" | curl -s -G -H @- -w '\nHTTP %{http_code}\n' "$SERVER$ENDPOINT" --data-urlencode 'maxBuilds=1'
```

The header goes through stdin, so the key does not show in the command or the process list. The last line of the output is the HTTP status code; the body is above it.

The test performance endpoints answer 503 until the Build Scan is processed, which can take a while after the build: add `availabilityWaitTimeoutSecs=120` to their query, and call again on a 503, up to 3 times.

Any other status but 200, 401, 403 and 404 (a 5xx, a 429) or a curl error: wait 30 seconds and call again, up to 3 times, before SKILL.md treats the call as failed.

## Find a build

A verification build is found by its tag, unique to the build: call `/api/builds` with `query=tag:<tag>`, `reverse=true`, `maxBuilds=1` and `models=<gradle | maven>-attributes`.

The build's `id` is the Build Scan ID. Its `models.<gradleAttributes | mavenAttributes>.model` has `hasFailed` and `buildDuration` (milliseconds). The build shows up once the Build Scan is processed: when the list is empty, wait 30 seconds and call again, up to 12 times, then say the build could not be found (SKILL.md says what follows). Without `reverse=true`, the query waits for builds received after the call instead of listing the existing ones.

## Server version

`GET /api/version`, open to any authenticated user, returns the Develocity server version.


## Verify the API can be accessed

Call `/api/builds` with `maxBuilds=1`, as above.
Access is granted when the status code is 200. A 404 can also mean the key lacks the permission to access build data via the API.

## Inspect the TD agent configuration

Needs admin access: tell the user first. Call the API as shown above.

1. List the agent pools: `GET /api/test-distribution/agent-pools`.
2. Read the status of each: `GET /api/test-distribution/agent-pools/{poolId}/status`.
3. Check that a pool has capacity, `maximumSize > 0` in the list, and the capabilities the tasks require: the requirements input, plus the `jdk=<major>` requirement TD adds implicitly, with the Java major version the tests run on (e.g. a pool of `jdk=17` agents does not take Java 21 tests). A pool can also be restricted to some project groups: when it is, say that the project must belong to one. With `connectedAgents` 0 in its status, `minimumSize` tells why: 0, the pool scaled to zero and starts agents on demand, so it serves the tasks; above 0, its agents are down, so it serves none. Every pool with capacity down is no agent; only the pools with a task's requirements down, while another is up, is agents down for that task (SKILL.md 5.3.2). Tell the user if agents should be provisioned or started.

If access is rejected, skip the check and say so.
