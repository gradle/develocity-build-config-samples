# Bazel

Manual: https://bazel.build/reference/command-line-reference#flag--flaky_test_attempts

Bazel reruns a failing test target with `--flaky_test_attempts`. A target that fails, then passes, is FLAKY in the Build Scan and the target succeeds.
The flag counts attempts, not retries: max retries + 1.

## Connected to Develocity

`.bazelrc` (or a file it imports) sets `--bes_backend` and `--bes_results_url` to the Develocity server.

## Minimum versions

Any Bazel version Develocity supports. Fail on flaky tests: Bazel has no option for it. Say so when it is asked for.

## Existing retry mechanisms

A build with any of these is already configured: report it and change nothing (SKILL.md step 3).

- `--flaky_test_attempts` in `.bazelrc` or the CI command.

`flaky = True` on test targets is not a build-wide retry: Bazel reruns those targets up to 3 attempts on every build. Configure the tool, leave them alone and mention them in the pull request; on CI, the `test-retry` config below sets the attempts of every target, those included. So with such targets, never set fewer than 3 attempts (max retries 2): with fewer, they would retry less on CI than they do today. When max retries below 2 is asked for, still write 3 attempts and say why in the pull request.

## Configuration

`.bazelrc` cannot read the environment: CI is whatever passes `--config=test-retry`. Add a dedicated config to `.bazelrc`:

```
test:test-retry --flaky_test_attempts=<max retries + 1>
```

Pass it unconditionally on every CI command running `bazel test`, in the pipeline or the script it calls. Only insert `--config=test-retry` right after `bazel test` in the existing command, keeping the rest as it is, e.g.:

```bash
bazel test --config=test-retry ${BAZEL_DV_FLAGS[@]+"${BAZEL_DV_FLAGS[@]}"} //...
```

(`${ARRAY[@]+"${ARRAY[@]}"}` expands an empty array on bash 3.2 with `set -u`, where `"${ARRAY[@]}"` fails.) Leave the existing Develocity configs and flags alone: moving a `--config=...` around changes which of its flags win, e.g. `--remote_upload_local_results`.

## Temporary flaky test

Attempts run in fresh sandboxes, so the marker goes outside of it, in a path given on the command line of the CI run only. The retry deletes it, so no run leaves it behind. With a shell test, in the `BUILD` file of an existing test package, after the check of SKILL.md step 5.2 (copy it first when it has uncommitted changes):

```python
sh_test(
    name = "temporary_flaky_test",
    srcs = ["temporary_flaky_test.sh"],
    tags = ["no-sandbox", "no-remote", "no-cache"],
)
```

On Bazel 8+, `sh_test` comes from `rules_shell`: when `MODULE.bazel` declares `bazel_dep(name = "rules_shell")`, add `load("@rules_shell//shell:sh_test.bzl", "sh_test")` at the top of the `BUILD` file, unless it is there already; else, a transitive `rules_shell` included, which is not visible as `@rules_shell` under Bzlmod, write the test in the language of its existing tests instead.

`temporary_flaky_test.sh`, executable:

```bash
#!/usr/bin/env bash
if [[ -n "${TEMPORARY_FLAKY_TEST_MARKER:-}" && -f "$TEMPORARY_FLAKY_TEST_MARKER" ]]; then
  rm "$TEMPORARY_FLAKY_TEST_MARKER" # the retry: passes, and leaves nothing behind
  exit 0
fi
if [[ -n "${TEMPORARY_FLAKY_TEST_MARKER:-}" ]]; then
  touch "$TEMPORARY_FLAKY_TEST_MARKER"
fi
echo "Fails on the first attempt only"
exit 1
```

## Verify

```
bazel test --config=test-retry --test_env=TEMPORARY_FLAKY_TEST_MARKER=<scratch dir>/temporary-flaky-test.marker //<package>:temporary_flaky_test
bazel test //<package>:temporary_flaky_test
```

`<scratch dir>` is any absolute directory the test can write to. The first passes, with the target `FLAKY, failed in 1 out of 2`. The second fails with `FAILED in <time>` on the target line, not `FAILED in <n> out of <n>`, and no `test_attempts/` directory: no retry. The `Executed 1 out of 1 test` summary is printed either way.
`bazel-testlogs/<package>/temporary_flaky_test/test_attempts/` keeps the log of the failed attempt. Bazel prints the Build Scan link even when the upload fails: add `--bes_upload_mode=wait_for_upload_complete` to see upload errors.
Locally, the Build Scan is published only when the developer's own git-ignored `develocity.bazelrc` holds the `--bes_header`. Never write or pass the key yourself: without that file, verify from the console only, and say in the pull request that the link was printed but the upload is not confirmed.
Restore the `BUILD` file (or `BUILD.bazel`) as SKILL.md step 5.2 says: with `git checkout` when it had no uncommitted change before the test, else from its copy in the scratch directory. Delete the script.
