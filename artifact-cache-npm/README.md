## Artifact Cache with npm

This sample demonstrates how to set up the [Develocity Artifact Cache][artifact-cache] for an npm build, on GitHub Actions and on GitLab CI/CD.
The Artifact Cache restores the npm cache in `~/.npm` before the build, so `npm ci` installs packages without downloading them, and stores new content after it.

### Requirements

- Develocity 2026.3 or later, an Edge node at version 2.3.0 or later, and the Artifact Cache entitlement on the license
- npm 5 or later, which every version of the GitHub Action and of the Artifact Cache CLI supports

### GitHub Actions

Requires the [Develocity Artifact Cache GitHub Action][action] 1.1.1 or later, and a [workload identity rule][workload-identity] on Develocity that accepts the repository's GitHub OIDC tokens.
Add these steps to a job, after `actions/checkout`, and grant the job the `id-token: write` permission, along with `contents: read` for the checkout:

```yaml
      - name: Set up Develocity Artifact Cache
        uses: gradle/develocity-artifact-cache-github-action@v1
        with:
          develocity-edge-url: https://edge.example.com
          develocity-auth: workload-identity
          develocity-oidc-audience: https://develocity.example.com
      - name: Build with npm
        run: npm ci && npm run build
```

- The action restores in its own step, and stores in a post step at the end of the job, only when the job succeeds.
- `develocity-edge-url` targets the Edge directly, which workload identity requires.
  With the built-in Edge of Develocity, set `develocity-edge-url` to the Develocity server URL and drop `develocity-oidc-audience`.
  Otherwise, set `develocity-oidc-audience` to the audience of the workload identity rule.
- The action names the cache image after the repository, workflow, job, branch and runner platform, and restores a new branch from the image of the pull request's base branch, or of the default branch.
  Version 1.2.0 and earlier leave the repository out, so repositories with the same workflow and job names, such as `CI` and `build`, share one image on the same Edge.
  With those versions, set `image-names` to names that include `${{ github.repository }}`.
- To authenticate with an access key instead, replace `develocity-auth` and `develocity-oidc-audience` with `develocity-access-key: ${{ secrets.DEVELOCITY_ACCESS_KEY }}`, holding the key in `<edge-host>=<key>` form.
- The action runs the CLI on the runner's Java 21 or later, so the job needs no `setup-java` step.
- A build that moves the npm cache, for example with `npm_config_cache`, needs `additional-cli-args: --npm-home=<path>`.

The cache activity shows in the job summary.

### GitLab CI/CD

There is no Artifact Cache integration for GitLab CI/CD, so the job runs the [Artifact Cache CLI][cli] itself.
Copy [`.gitlab-ci.yml`](.gitlab-ci.yml), or merge its `default`, `variables`, `.artifact-cache` anchor and `build` job into an existing one, set `AC_EDGE_HOST`, and add a masked CI/CD variable `AC_ACCESS_KEY` that holds a Develocity access key with the permission to read and write Build Cache data.

- The job downloads the CLI from the Edge, runs `restore` in `before_script`, and `store` in `after_script` only when the job succeeds.
  Cache problems never fail the job: the CLI exits 0 on cache errors, and the job runs without the cache when the Java install or the download fails, or the CLI cannot run.
- Develocity also accepts the `id_tokens` of GitLab CI/CD jobs through [workload identity][workload-identity], which avoids a long-lived access key.
- CLI 1.11.0 and later name the cache image after the project, job, branch and runner architecture, and restore a new branch from the image of the merge request's target branch, or of the default branch.
  Earlier versions need an explicit `--image-name` for each command.
- The job installs Java 21 for the CLI, which the `node` image lacks. A job image that already has Java 21 saves that step.

### Verification

The [verification workflow](../.github/workflows/artifact-cache-npm-verification.yml) runs the GitHub Actions steps above and the `build` job of `.gitlab-ci.yml`, through [gitlab-ci-local](https://github.com/firecow/gitlab-ci-local), against the Develocity Solutions instance.
It fails when the cache reports failures, and when the GitHub Actions steps differ from the snippet above in anything but the placeholder URLs and the pinned action versions.

[artifact-cache]: https://docs.develocity.ai/artifact-cache/current/
[action]: https://github.com/gradle/develocity-artifact-cache-github-action
[workload-identity]: https://develocity.ai/help/workload-identity
[cli]: https://docs.develocity.ai/artifact-cache/current/reference/cli-commands/
