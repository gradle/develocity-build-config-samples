# Pipelines

Two pipelines:

- **Build**, on every push and pull request: builds the project, publishes it to the CI agent's local Maven repository only, and runs the example builds against it.
- **Release**, started by hand on the default branch: runs `release.sh`, then tags the commit `v<version>` and creates the release with the notes.

The Gradle wrapper needs JDK 17 or newer to run. The sample compiles for Java 8 through a toolchain, which the foojay plugin downloads when the agent has no JDK 8. Maven compiles for Java 8 with the agent's JDK.

| Project | Build                                 | Examples                                                                                  |
| ------- | ------------------------------------- | ----------------------------------------------------------------------------------------- |
| Gradle  | `./gradlew build publishToMavenLocal` | `(cd examples/gradle && ./gradlew build)`                                                 |
| Maven   | `./mvnw -B install`                   | `(cd examples/maven && ./mvnw -B verify)`                                                 |
| Both    | `./gradlew build publishToMavenLocal` | `(cd examples/gradle && ./gradlew build)`, then `(cd examples/maven && ./mvnw -B verify)` |

The example builds publish Build Scans to the Develocity server. Without an access key on the agent, the upload fails with a warning and the build still passes. With `DEVELOCITY_ACCESS_KEY` as a CI secret, add it to the build pipeline's environment.

## Credentials

The release pipeline sets the publication credentials from the CI secrets named by the credential variables, under the names the build reads:

| Project      | `<USERNAME_ENV>`                          | `<PASSWORD_ENV>`                          |
| ------------ | ----------------------------------------- | ----------------------------------------- |
| Gradle, both | `ORG_GRADLE_PROJECT_organizationUsername` | `ORG_GRADLE_PROJECT_organizationPassword` |
| Maven        | `<USERNAME_VAR>`                          | `<PASSWORD_VAR>`                          |

## GitHub Actions

`.github/workflows/build.yml`:

```yaml
name: Build

on:
  push:
    branches: [main]
  pull_request:

permissions:
  contents: read

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7
      - uses: actions/setup-java@d1374f8ac74474200d16ef8ecee22c7ae7a51880 # v6
        with:
          distribution: temurin
          java-version: 17
      - name: Build
        run: <build command>
      - name: Example build
        run: <examples command>
```

With Gradle, add `gradle/actions/setup-gradle@8da46b539cd8fe6ab27ca75128919a18d757604c # v6` after `setup-java`, in both workflows, for its caching. For both, one step per example build.

`.github/workflows/release.yml`:

```yaml
name: Release

on:
  workflow_dispatch:

permissions:
  contents: write

jobs:
  release:
    runs-on: ubuntu-latest
    if: github.ref_name == github.event.repository.default_branch
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7
        with:
          fetch-depth: 0
      - uses: actions/setup-java@d1374f8ac74474200d16ef8ecee22c7ae7a51880 # v6
        with:
          distribution: temurin
          java-version: 17
      - name: Publish
        run: ./release.sh
        env:
          <USERNAME_ENV>: ${{ secrets.<USERNAME_VAR> }}
          <PASSWORD_ENV>: ${{ secrets.<PASSWORD_VAR> }}
      - name: Tag and create the release
        run: |
          version=$(cat release-version.txt)
          gh release create "v$version" --target "$GITHUB_SHA" --title "$version" --notes-file release-notes.md
        env:
          GH_TOKEN: ${{ github.token }}
```

With GitHub Packages, `permissions` adds `packages: write`, and the publish step's environment is `<USERNAME_ENV>: ${{ github.actor }}` and `<PASSWORD_ENV>: ${{ github.token }}`, with no secret to define.

## GitLab CI

Not run by the skill's authors yet: say so when handing over.

`.gitlab-ci.yml`:

```yaml
stages: [build, release]

default:
  image: eclipse-temurin:17-jdk

build:
  stage: build
  script:
    - <build command>
    - <examples command>

release:
  stage: release
  rules:
    - if: $CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH
      when: manual
  variables:
    GIT_DEPTH: 0
    <USERNAME_ENV>: $<USERNAME_VAR>
    <PASSWORD_ENV>: $<PASSWORD_VAR>
  before_script:
    - apt-get update -qq && apt-get install -y -qq git
  script:
    - ./release.sh
    - echo "RELEASE_VERSION=$(cat release-version.txt)" > release.env
  artifacts:
    paths: [release-notes.md]
    reports:
      dotenv: release.env

create-release:
  stage: release
  needs: [release]
  image: registry.gitlab.com/gitlab-org/release-cli:latest
  rules:
    - if: $CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH
  script:
    - echo "Releasing $RELEASE_VERSION"
  release:
    tag_name: v$RELEASE_VERSION
    ref: $CI_COMMIT_SHA
    name: $RELEASE_VERSION
    description: release-notes.md
```

`<USERNAME_VAR>` and `<PASSWORD_VAR>` are masked and protected CI/CD variables of the project. For Maven, `<USERNAME_ENV>` is `<USERNAME_VAR>`: drop the two mapping lines.

## Jenkins

Not run by the skill's authors yet: say so when handing over.

`Jenkinsfile`, with the credentials as a Jenkins "Username with password" credential, whose ID the user gives (default `organization-repository`):

```groovy
pipeline {
    agent any
    parameters {
        booleanParam(name: 'RELEASE', defaultValue: false, description: 'Publish the version of the project and tag it')
    }
    stages {
        stage('Build') {
            steps {
                sh '<build command>'
                sh '<examples command>'
            }
        }
        stage('Release') {
            when {
                allOf {
                    branch 'main'
                    expression { params.RELEASE }
                }
            }
            steps {
                sh 'git fetch --tags'
                withCredentials([usernamePassword(credentialsId: 'organization-repository', usernameVariable: '<USERNAME_ENV>', passwordVariable: '<PASSWORD_ENV>')]) {
                    sh './release.sh'
                }
                sh 'git tag "v$(cat release-version.txt)" && git push origin "v$(cat release-version.txt)"'
            }
        }
    }
}
```

Pushing the tag needs the job's Git credentials to allow it. The release notes stay in `CHANGELOG.md`: Jenkins has no release page.

## Other providers

Write no pipeline. The README's "Releasing" section gives the steps: run `./release.sh` with `<USERNAME_ENV>` and `<PASSWORD_ENV>` set, then tag the commit `v$(cat release-version.txt)` and push the tag.
