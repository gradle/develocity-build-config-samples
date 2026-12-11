# Pipelines

Two pipelines:

- **Build**, on every push and pull request: builds the project, publishes it to the CI agent's local Maven repository only, and runs the example builds against it.
- **Release**, started by hand on the default branch: runs `release.sh`, then tags the commit `v<version>` and creates the release with the notes.

The Gradle wrapper needs JDK 17 or newer to run. The sample compiles for Java 8 through a toolchain, which the foojay plugin downloads when the agent has no JDK 8. Maven compiles for Java 8 with the agent's JDK.

| Project | Build                                 | Examples                                                                                  |
| ------- | ------------------------------------- | ----------------------------------------------------------------------------------------- |
| Gradle  | `./gradlew build publishToMavenLocal -Dmaven.repo.local="$PWD/.m2/repository"` | `(cd examples/gradle && ./gradlew build -Dmaven.repo.local="$PWD/../../.m2/repository")` |
| Maven   | `./mvnw -B install -Dmaven.repo.local="$PWD/.m2/repository"` | `(cd examples/maven && ./mvnw -B clean verify -Dmaven.repo.local="$PWD/../../.m2/repository")` |
| Both    | `./gradlew build publishToMavenLocal -Dmaven.repo.local="$PWD/.m2/repository"` | `(cd examples/gradle && ./gradlew build -Dmaven.repo.local="$PWD/../../.m2/repository")`, then `(cd examples/maven && ./mvnw -B clean verify -Dmaven.repo.local="$PWD/../../.m2/repository")` |

Every command uses the workspace's `.m2/repository`, never `~/.m2/repository`: an unreleased version installed there would be picked up by the other builds on a persistent agent or a developer's machine, since `(,2.0.0)` considers locally installed versions, as `1.+` does for a build with `mavenLocal()`. The same commands go in the README's "Building" section.

With the build cache on CI only, the Gradle example command adds `--build-cache`, as the builds of the organization do (`references/build-cache.md`).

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

With Gradle, add `gradle/actions/setup-gradle@8da46b539cd8fe6ab27ca75128919a18d757604c # v6` after `setup-java`, in both workflows, for its caching. For both, one step per example build in `build.yml`; the release job runs both commands in its one Build step.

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
      - name: Build
        run: |
          <build command>
          <examples command>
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

The release job builds and runs the examples again before publishing: a manual workflow cannot wait for the build workflow of the same commit, so it checks the commit itself.

With GitHub Packages, `permissions` adds `packages: write`, and the publish step's environment is `<USERNAME_ENV>: ${{ github.actor }}` and `<PASSWORD_ENV>: ${{ github.token }}`, with no secret to define.

## GitLab CI

Not run by the skill's authors yet: say so when handing over.

`.gitlab-ci.yml`:

```yaml
stages: [build, release]

default:
  image: eclipse-temurin:17.0.21_9-jdk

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
      allow_failure: true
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
  image: registry.gitlab.com/gitlab-org/release-cli:v0.24.0
  rules:
    - if: $CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH
  script:
    - test -n "$RELEASE_VERSION" || { echo "The release job failed: nothing to create"; exit 1; }
    - echo "Releasing $RELEASE_VERSION"
  release:
    tag_name: v$RELEASE_VERSION
    ref: $CI_COMMIT_SHA
    name: $RELEASE_VERSION
    description: release-notes.md
```

`allow_failure: true` keeps the default branch's pipelines from showing as blocked while nobody releases. The images are pinned, like the GitHub Actions: update them on purpose. `<USERNAME_VAR>` and `<PASSWORD_VAR>` are masked and protected CI/CD variables of the project. For Maven, `<USERNAME_ENV>` is `<USERNAME_VAR>`: drop the two mapping lines.

## Jenkins

Not run by the skill's authors yet: say so when handing over.

`Jenkinsfile`, with the credentials as a Jenkins "Username with password" credential with the ID `organization-repository`, which the hand-over and the README tell the user to create:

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
                expression { params.RELEASE && (env.GIT_BRANCH ?: '').replaceFirst('^origin/', '') == 'main' }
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

`GIT_BRANCH` is `main` in a Multibranch Pipeline and `origin/main` in a Pipeline job from SCM: the expression works in both, where `when { branch 'main' }` only works in a Multibranch Pipeline. `main` is the branch the skill creates: use the repository's default branch if it differs. Pushing the tag needs the job's Git credentials to allow it. The release notes stay in `CHANGELOG.md`: Jenkins has no release page.

## Other providers

Write no pipeline. The README's "Releasing" section gives the steps: run `./release.sh` with `<USERNAME_ENV>` and `<PASSWORD_ENV>` set, then tag the commit `v$(cat release-version.txt)` and push the tag.
