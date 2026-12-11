## Artifact Cache with Maven

This sample demonstrates how to set up the [Develocity Artifact Cache][artifact-cache] for a Maven build, on GitHub Actions and on GitLab CI/CD.
The Artifact Cache restores the Maven local repository and Maven wrapper distribution before the build, and stores new content after it.

### Requirements

- Develocity 2026.3 or later, an Edge node at version 2.3.0 or later, and the Artifact Cache entitlement on the license
- Maven 3.6.2 or later, and the Develocity Maven extension 2.4.0 or later to keep dependencies the build no longer uses out of the cache
- The [Common Custom User Data Maven extension][ccud] 2.1.0 or later, as in [`extensions.xml`](.mvn/extensions.xml), to capture the cache activity in the Build Scan

### GitHub Actions

Requires the [Develocity Artifact Cache GitHub Action][action] 1.1.1 or later, and a [workload identity rule][workload-identity] on Develocity that accepts the repository's GitHub OIDC tokens.
Add these steps to a job, after `actions/checkout`, and grant the job the `id-token: write` permission, along with `contents: read` for the checkout:

```yaml
      - name: Set up JDK 21
        uses: actions/setup-java@v6
        with:
          java-version: '21'
          distribution: 'temurin' # no cache input: the Artifact Cache replaces it
      - name: Set up Develocity Artifact Cache
        uses: gradle/develocity-artifact-cache-github-action@v1
        with:
          develocity-edge-url: https://edge.example.com
          develocity-auth: workload-identity
          develocity-oidc-audience: https://develocity.example.com
      - name: Build with Maven
        run: ./mvnw verify -B
        env:
          DEVELOCITY_ACCESS_KEY: ${{ secrets.DEVELOCITY_ACCESS_KEY }}
```

- The action restores in its own step, and stores in a post step at the end of the job, only when the job succeeds.
- `develocity-edge-url` targets the Edge directly, which workload identity requires.
  With the built-in Edge of Develocity, set `develocity-edge-url` to the Develocity server URL and drop `develocity-oidc-audience`.
  Otherwise, set `develocity-oidc-audience` to the audience of the workload identity rule.
- The action names the cache image after the repository, workflow, job, branch and runner platform, and restores a new branch from the image of the pull request's base branch, or of the default branch.
  Version 1.2.0 and earlier leave the repository out, so repositories with the same workflow and job names, such as `CI` and `build`, share one image on the same Edge.
  With those versions, set `image-names` to names that include `${{ github.repository }}`.
- To authenticate with an access key instead, replace `develocity-auth` and `develocity-oidc-audience` with `develocity-access-key: ${{ secrets.DEVELOCITY_ACCESS_KEY }}`.
  With a dedicated Edge, the secret then needs an entry for each host, `<develocity-host>=<key>;<edge-host>=<key>`: the action reads the Edge's entry, and the build the server's.
  With the built-in Edge, `<develocity-host>=<key>` covers both.
- A build that moves the local repository, for example with `-Dmaven.repo.local`, needs `additional-cli-args: --maven-repository=<path>`.
- The action uses its credential only for the cache. The build publishes Build Scans with its own, `DEVELOCITY_ACCESS_KEY`, in `<develocity-host>=<key>` form.

The cache activity shows in the job summary, and in the Build Scan through the `ARTIFACT_CACHE` tag and the restore metrics captured as custom values.
The CLI leaves the restore metrics in a Groovy script in `~/.m2/.develocity/custom-user-data`, which only the Common Custom User Data Maven extension evaluates: without it, the Build Scan shows no cache activity.

### GitLab CI/CD

There is no Artifact Cache integration for GitLab CI/CD, so the job runs the [Artifact Cache CLI][cli] itself.
Copy [`.gitlab-ci.yml`](.gitlab-ci.yml), or merge its `default`, `variables`, `include`, `.artifact-cache` anchor and `build` job into an existing one, and set `AC_EDGE_HOST` and `DV_SERVER`.
The job takes the access key from `DEVELOCITY_ACCESS_KEY`, the masked CI/CD variable the build publishes Build Scans with: its entry for `AC_EDGE_HOST`, or else for `DV_SERVER`, so one `<develocity-host>=<key>` entry covers both. The key's user also needs the permission to read and write Build Cache data.

- The job downloads the CLI from the Edge, runs `restore` in `before_script`, and `store` in `after_script` only when the job succeeds.
  Cache problems never fail the job: the CLI exits 0 on cache errors, and the job runs without the cache when the download fails or the CLI cannot run.
- Develocity also accepts the `id_tokens` of GitLab CI/CD jobs through [workload identity][workload-identity], which avoids a long-lived access key.
- CLI 1.11.0 and later name the cache image after the project, job, branch and runner architecture, and restore a new branch from the image of the merge request's target branch, or of the default branch.
  Earlier versions need an explicit `--image-name` for each command.
- The job applies the [Develocity GitLab template](https://github.com/gradle/develocity-gitlab-templates), which connects the build to Develocity and exchanges `DEVELOCITY_ACCESS_KEY` for a short-lived token to publish Build Scans.

### Verification

The [verification workflow](../.github/workflows/artifact-cache-maven-verification.yml) runs the GitHub Actions steps above and the `build` job of `.gitlab-ci.yml`, through [gitlab-ci-local](https://github.com/firecow/gitlab-ci-local), against the Develocity Solutions instance.
It fails when the cache reports failures, and when the GitHub Actions steps differ from the snippet above in anything but the placeholders and the pinned action versions.

[artifact-cache]: https://docs.develocity.ai/artifact-cache/current/
[action]: https://github.com/gradle/develocity-artifact-cache-github-action
[workload-identity]: https://develocity.ai/help/workload-identity
[cli]: https://docs.develocity.ai/artifact-cache/current/reference/cli-commands/
[ccud]: https://github.com/gradle/common-custom-user-data-maven-extension
