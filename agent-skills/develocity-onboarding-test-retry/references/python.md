# Python

Manual: https://docs.develocity.ai/python/current/python-agent/#detecting-flaky-tests

The agent (beta) reports the retries of the [pytest-retry](https://pypi.org/project/pytest-retry/) plugin. A test that fails, then passes, is FLAKY in the Build Scan. Python tests are not in the cross-build Tests Dashboard.

## Connected to Develocity

The `develocity-agent` package is installed (often from `https://develocity-python-pkgs.gradle.com/develocity_agent-<version>-py3-none-any.whl` in a requirements file or `pyproject.toml`), and `.develocity.py` at the project root sets `develocity_url`.

## Minimum versions

Agent 0.10, pytest only. Another runner (`unittest`, `nose`) is not supported: skip and say so.

Fail on flaky tests: not supported by the agent or pytest-retry. Say so when it is asked for.

## Existing retry mechanisms

A build with any of these is already configured: report it and change nothing (SKILL.md step 3).

- `pytest-rerunfailures`, with `--reruns` in `addopts` or the CI commands. Also tell the user that the Develocity agent reports its reruns as passed, not flaky: moving to pytest-retry is how flaky tests would show up in Develocity, which the project may do on its own.
- `pytest-retry` with `retries` in the pytest configuration, or `--retries` in `addopts` or the CI commands.

`pytest-rerunfailures` installed without such a build-wide setting, e.g. only for `@pytest.mark.flaky(reruns=...)` markers on a few tests, is not a configured retry, but pytest-retry cannot be added next to it, as both register the `flaky` marker. Skip the build, change nothing, and report it under "Not changed" as "pytest-rerunfailures installed, which conflicts with pytest-retry", not as "test retry already configured".

pytest-retry `@pytest.mark.flaky` markers on a few tests, without a build-wide setting, are not a build-wide retry: configure pytest-retry, leave the markers alone and mention them in the pull request.

## Configuration

Add `pytest-retry`, pinned the way pytest is (take the latest version from `python3 -m pip index versions pytest-retry`, or let `uv add`/`poetry add` pick it), where the project declares its test dependencies, next to pytest: `requirements-dev.txt`, `requirements-test.txt`, the `test`/`dev` extra or dependency group of `pyproject.toml`, `tox.ini` `deps`, ... Before adding it, copy the declaration file and the lock file to the scratch directory. With a lock file (`poetry.lock`, `uv.lock`, `Pipfile.lock`), add it with the project's tool, which updates the lock without upgrading the other dependencies, and commit both: `poetry add --group <group> pytest-retry`, `uv add --group <group> pytest-retry` (or `--optional <extra>`), `pipenv install --dev pytest-retry`. Never run `poetry lock` (Poetry 1.x upgrades every dependency without `--no-update`) or `pipenv lock`, which re-resolve the whole project. Whatever the version, check the lock diff afterwards: only `pytest-retry` and the dependencies it brings may appear. When another locked version changed, restore the lock and the declaration from those copies, never with `git checkout`, which would drop the user's uncommitted changes, and say in the pull request that the dependency must be added by hand.

Turn it on for CI only in the `conftest.py` of the rootdir: the directory of the pytest configuration file (`pytest.ini`, `pyproject.toml` with `[tool.pytest.ini_options]`, `tox.ini`, `setup.cfg`), else the project root. Create it when it does not exist. A `conftest.py` deeper down is loaded only for the tests under it, so it would miss the others:

```python
import os


def pytest_configure(config):
    if "<CI_VAR>" in os.environ and config.getoption("retries", default=None) is None:
        config.option.retries = 2
```

In an existing `conftest.py`, add `import os` to the imports. When it already defines `pytest_configure`, add the two lines at the start of that function's body, with its own parameter name, instead of a second definition, which would replace it. Else add the function at the end. With several CI variables: `any(v in os.environ for v in ("A", "B"))`. A `--retries` given on the command line wins, `--retries 0` included.

## Temporary flaky test

Next to the existing tests, e.g. `tests/test_temporary_flaky.py`:

```python
attempts = 0


def test_temporary_flaky():
    global attempts
    attempts += 1
    assert attempts > 1, "Fails on the first attempt only"
```

pytest-retry reruns in the same process, so a counter is enough.

## Verify


Run pytest the way CI does (`uv run pytest`, `poetry run pytest`, or `python -m pytest` in the virtual environment), with the dependencies installed:

```
<CI_VAR>=true python -m pytest <path to the temporary test>
env -u <CI_VAR> python -m pytest <path to the temporary test>
```

The first passes, with the test retried once (pytest-retry prints `1 passed, 1 retried`), and the agent prints a Build Scan link where the test is FLAKY. The second fails: no retry. Without an access key, the agent prints `Publishing Build Scan to Develocity...` and no link: no Build Scan, say so in the pull request.
