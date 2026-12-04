# Bazel: `.bazelrc`

The sample puts the server, the Build Event Protocol and the remote cache in the `develocity`
config that every build uses. Leave out its `--remote_cache` line: Bazel fails the build on an
unreachable or unauthenticated remote cache (`Failed to query remote execution capabilities`, exit
34), and the cache is the `develocity-onboarding-build-cache` skill's job, which only turns it on
where a key exists. Add:

```
# A failed Build Event Protocol upload fails the build unless Bazel is told not to wait for it.
# Without this, every build breaks until the access key exists.
common:develocity --bes_upload_mode=nowait_for_upload_complete

# Where a developer keeps their Authorization header locally. Gitignored, never committed.
try-import %workspace%/develocity.bazelrc
```

`test` inherits every `build` line, so do not add `test` variants of `--config=develocity`: Bazel
would warn that the config was expanded twice. Add `develocity.bazelrc` to `.gitignore`.

Bazel needs no CI variable: the key check in the CI script (below) is what tells CI apart.

## Merging

Append to an existing `.bazelrc`; never replace it. Keep its own configs and `try-import` lines,
and add the sample's lines and the block above after them. An existing `--bes_backend` or
`--bes_results_url` is covered by step 2: stop and ask. An existing `--remote_cache` stays as it is.

## CI wiring (step 6)

The build command needs `--bes_header=Authorization=Bearer $DEVELOCITY_ACCESS_KEY`, **only when the
key is non-empty**. Passed unconditionally, a fork's build or any build before the secret exists
sends an empty token, and every upload is refused. Guard it in the shell that runs Bazel, which may
be a script the pipeline calls rather than the pipeline file:

```bash
BAZEL_DV_FLAGS=()
if [[ -n "${DEVELOCITY_ACCESS_KEY:-}" ]]; then
  BAZEL_DV_FLAGS=("--bes_header=Authorization=Bearer ${DEVELOCITY_ACCESS_KEY}")
fi
bazel test ${BAZEL_DV_FLAGS[@]+"${BAZEL_DV_FLAGS[@]}"} //...
```

The `${…[@]+…}` form expands an empty array safely under `set -u` on bash before 4.4, as on macOS.
The build cache skill later adds its flags to this check.

Passing the key as a header on the command line is fine: the `Authorization` value is redacted in
Build Scans. A `--credential_helper` would keep it off the command line, but needs a helper
installed on every agent; use one only when the repository already does.
