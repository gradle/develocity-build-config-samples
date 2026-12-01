# Bazel

Manual: https://bazel.build/reference/command-line-reference#flag--flaky_test_attempts

Bazel reruns a failing test target with `--flaky_test_attempts`. A target that fails, then passes, is FLAKY in the Build Scan and the target succeeds.
The flag counts attempts, not retries: max retries + 1.

## Connected to Develocity

`.bazelrc` (or a file it imports) sets `--bes_backend` and `--bes_results_url` to the Develocity server.

## Minimum versions

Any Bazel version Develocity supports. Fail on flaky tests: Bazel has no option for it. Say so when it is asked for.

## Existing retry mechanisms

- `--flaky_test_attempts` in `.bazelrc` or the CI command: when it applies to every build, move it under the CI config below with the max retries.
- `flaky = True` on test targets: Bazel already reruns them up to 3 attempts on every build. Leave them alone and mention them in the pull request; on CI, the flag below sets the attempts of every target, those included.

## Configuration

`.bazelrc` cannot read the environment: CI is whatever passes `--config=ci`. Reuse the `ci` config when the project has one (the `develocity-onboarding` skill adds `common:ci`), else create it:

```
test:ci --flaky_test_attempts=<max retries + 1>
```

Then check that every CI command running `bazel test` passes `--config=ci`, whether or not an access key is set: the `develocity-onboarding` skill only adds it when `DEVELOCITY_ACCESS_KEY` is set, so builds without a key would not retry. Add it unconditionally to the test command, in the pipeline or the script it calls:

```bash
bazel test --config=ci "${BAZEL_DV_FLAGS[@]}" //...
```

Every line of the `ci` config then applies to CI runs without a key too, e.g. `common:ci --remote_upload_local_results=true`: harmless without a remote cache, but check each line and say in the pull request that `--config=ci` is no longer tied to the key.

Repeating `--config=ci` makes Bazel warn that the config was expanded twice: when the command already gets it from `BAZEL_DV_FLAGS`, take it out of there.

## Temporary flaky test

Attempts run in fresh sandboxes, so the marker goes outside of it, in a path given on the command line of the CI run only. The retry deletes it, so no run leaves it behind. With a shell test, in the `BUILD` file of an existing test package:

```python
sh_test(
    name = "temporary_flaky_test",
    srcs = ["temporary_flaky_test.sh"],
    tags = ["no-sandbox", "no-remote", "no-cache"],
)
```

On Bazel 8+, `sh_test` needs `load("@rules_shell//shell:sh_test.bzl", "sh_test")` and `bazel_dep(name = "rules_shell", version = "<latest>")` in `MODULE.bazel`: when the project does not have them, write the test in the language of its existing tests instead.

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
bazel test --config=ci --test_env=TEMPORARY_FLAKY_TEST_MARKER=<scratch dir>/temporary-flaky-test.marker //<package>:temporary_flaky_test
bazel test //<package>:temporary_flaky_test
```

`<scratch dir>` is any absolute directory the test can write to. The first passes, with the target `FLAKY, failed in 1 out of 2`. The second fails with `FAILED in <time>` on the target line, not `FAILED in <n> out of <n>`, and no `test_attempts/` directory: no retry. The `Executed 1 out of 1 test` summary is printed either way.
`bazel-testlogs/<package>/temporary_flaky_test/test_attempts/` keeps the log of the failed attempt. Bazel prints the Build Scan link even when the upload fails: add `--bes_upload_mode=wait_for_upload_complete` to see upload errors.
Locally, the Build Scan is published only when the developer's own git-ignored `develocity.bazelrc` holds the `--bes_header`. Never write or pass the key yourself: without that file, verify from the console only, and say in the pull request that the link was printed but the upload is not confirmed.
Remove the target, its script, and any `rules_shell` dependency added for it.
