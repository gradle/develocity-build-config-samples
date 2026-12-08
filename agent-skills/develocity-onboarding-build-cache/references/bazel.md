# Bazel: `.bazelrc`, the CI script

## Connected

A `develocity` config in `.bazelrc` whose `--bes_backend` points at the Develocity server.

## Current state

| Found | Means |
| --- | --- |
| No `--remote_cache` | the normal case |
| A `remote-cache` config on the Develocity server | the Develocity cache is already configured: review it. The layout an earlier `develocity-onboarding` wrote, `common:ci --remote_upload_local_results=true` with CI passing `--config=remote-cache --config=ci`, is equivalent: leave it, since a pipeline that passes an undefined `--config=ci` fails |
| `--remote_cache` on the Develocity server in a config every build uses, such as the sample's `develocity` config | every build without a key fails: move it into `remote-cache`, as below |
| `--remote_cache` or `--remote_executor` on another service | another remote cache: step 2 |

## Configuration

Bazel treats an unreachable or unauthenticated remote cache as a build failure (`Failed to query
remote execution capabilities`, exit 34), and no flag turns that into a warning:
`--remote_local_fallback` and the circuit-breaker flags do not cover the capability query. So the
remote cache is opt-in: CI turns it on only when it has a key, and a developer in their own
`develocity.bazelrc`. Append to `.bazelrc`, after the `develocity` lines:

```
# The remote cache is only switched on where credentials exist: CI adds --config=remote-cache with
# the Authorization header, a developer does the same in develocity.bazelrc. Bazel fails the build
# on an unreachable or unauthenticated cache, so it cannot be on by default.
common:remote-cache --remote_cache=grpcs://<cache host>

# Read-only by default; CI turns uploads on after --config=remote-cache.
build:remote-cache --remote_upload_local_results=false
```

These comments stay: they explain flags whose removal silently breaks a build.

`<cache host>` is the server's host. Bazel has no Edge discovery: an Edge or a Build Cache Node
goes here only when the user confirms it serves Bazel.
`develocity-onboarding` already added `try-import %workspace%/develocity.bazelrc` and gitignored
the file; add both when missing.

`test` inherits every `build` line, so do not add `test` variants.

## CI wiring

`develocity-onboarding` left a key check in the shell that runs Bazel, which passes the Build Event
Protocol header only when the key is non-empty. Add the cache flags to it:

```bash
BAZEL_DV_FLAGS=()
if [[ -n "${DEVELOCITY_ACCESS_KEY:-}" ]]; then
  BAZEL_DV_FLAGS=("--bes_header=Authorization=Bearer ${DEVELOCITY_ACCESS_KEY}"
    --config=remote-cache --remote_upload_local_results=true
    "--remote_cache_header=Authorization=Bearer ${DEVELOCITY_ACCESS_KEY}")
fi
bazel test ${BAZEL_DV_FLAGS[@]+"${BAZEL_DV_FLAGS[@]}"} //...
```

The `${…[@]+…}` form expands an empty array safely under `set -u` on bash before 4.4, as on macOS.
`--remote_upload_local_results=true` comes after `--config=remote-cache`, so it wins. Never pass
the cache flags outside the check: a fork's build, or any build before the secret exists, would send
an empty token to the cache and fail. With several CI providers, each pipeline gets the same flags.

## Checks

| Check | Command | Expect |
| --- | --- | --- |
| Loads | `bazel build --nobuild --announce_rc //...` | parses; `--remote_cache` is not among the flags applied |
| The script | `shellcheck <script>`, when installed | clean |

The key check itself runs on the pull request's own CI.

## Pull request

Say how a developer reads from the cache: add `common --config=remote-cache` and
`common --remote_cache_header=Authorization=Bearer <access key>` to their gitignored
`develocity.bazelrc`.
