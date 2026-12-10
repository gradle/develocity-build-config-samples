# CI provider environment variables

The variable identifying each provider, and the file that shows the repository uses it. Presence is
the check, never the value, since providers disagree on whether it is `true`, `1` or a URL. This is
the same list as `develocity-onboarding`'s, kept here so the skill works on its own.

| Provider | Environment variable | Marker in the repository |
| --- | --- | --- |
| GitHub Actions | `GITHUB_ACTIONS` | `.github/workflows/` |
| GitLab CI | `GITLAB_CI` | `.gitlab-ci.yml` |
| Jenkins | `JENKINS_URL` | `Jenkinsfile` |
| Hudson | `HUDSON_URL` | none |
| TeamCity | `TEAMCITY_VERSION` | `.teamcity/` |
| CircleCI | `CIRCLE_BUILD_URL` | `.circleci/config.yml` |
| Bamboo | `bamboo_resultsUrl` | `bamboo-specs/` |
| Travis CI | `TRAVIS_JOB_ID` | `.travis.yml` |
| Bitrise | `BITRISE_BUILD_URL` | `bitrise.yml` |
| GoCD | `GO_SERVER_URL` | none |
| Azure Pipelines | `TF_BUILD` | `azure-pipelines.yml` |
| Buildkite | `BUILDKITE` | `.buildkite/` |
| Bitbucket Pipelines | `BITBUCKET_BUILD_NUMBER` | `bitbucket-pipelines.yml` |

`CI` is not a row: plenty of providers leave it unset (Jenkins, TeamCity, Bamboo, GoCD), and some
developers export it locally. A provider without a marker (Hudson, GoCD) is found only by asking.
