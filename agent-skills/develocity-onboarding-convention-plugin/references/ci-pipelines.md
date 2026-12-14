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
    environment: release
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

The `if` only skips the job: a workflow pushed on any branch can still read the repository's secrets. The `release` environment keeps the credentials to the default branch, once the user creates it before the first release, in *Settings > Environments*: deployment branches limited to the default branch, and `<USERNAME_VAR>` and `<PASSWORD_VAR>` as secrets of that environment, not of the repository. GitHub creates a missing environment on the first run, unprotected. The hand-over and the README say so.

With GitHub Packages, `permissions` adds `packages: write`, and the publish step's environment is `<USERNAME_ENV>: ${{ github.actor }}` and `<PASSWORD_ENV>: ${{ github.token }}`, with no secret to define. The environment does not protect GitHub Packages: any workflow of the repository can ask for `packages: write` and publish. Say so in the hand-over and the README, with branch protection and reviews on workflow changes as what limits it.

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
    - 'test -n "$RELEASE_VERSION" || { echo "The release job failed, nothing to create"; exit 1; }'
    - echo "Releasing $RELEASE_VERSION"
  release:
    tag_name: v$RELEASE_VERSION
    ref: $CI_COMMIT_SHA
    name: $RELEASE_VERSION
    description: release-notes.md
```

`allow_failure: true` keeps the default branch's pipelines from showing as blocked while nobody releases. The images are pinned, like the GitHub Actions: update them on purpose. `<USERNAME_VAR>` and `<PASSWORD_VAR>` are masked and protected CI/CD variables of the project: protected variables reach the pipelines of protected branches only, so the default branch must be protected, and no other branch. For Maven, `<USERNAME_ENV>` is `<USERNAME_VAR>`: drop the two mapping lines.

A script line that holds `: ` (a colon and a space) must be quoted, as the `test` line is: unquoted, YAML reads it as a mapping, and GitLab rejects the whole file, so no job runs. Step 7 checks it (see "Check the pipelines" below).

## Jenkins

Not run by the skill's authors yet: say so when handing over.

`Jenkinsfile`, with two Jenkins "Username with password" credentials, which the hand-over and the README tell the user to create: `organization-repository`, the publication credentials, and `organization-git`, a user and token that may push tags to the project's Git repository:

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
                withCredentials([gitUsernamePassword(credentialsId: 'organization-git', gitToolName: 'Default')]) {
                    sh 'git fetch --tags'
                }
                withCredentials([usernamePassword(credentialsId: 'organization-repository', usernameVariable: '<USERNAME_ENV>', passwordVariable: '<PASSWORD_ENV>')]) {
                    sh './release.sh'
                }
                withCredentials([gitUsernamePassword(credentialsId: 'organization-git', gitToolName: 'Default')]) {
                    sh 'git tag "v$(cat release-version.txt)" && git push origin "v$(cat release-version.txt)"'
                }
            }
        }
    }
}
```

`GIT_BRANCH` is `main` in a Multibranch Pipeline and `origin/main` in a Pipeline job from SCM: the expression works in both, where `when { branch 'main' }` only works in a Multibranch Pipeline. `main` is the branch the skill creates: use the repository's default branch if it differs. The release notes stay in `CHANGELOG.md`: Jenkins has no release page.

`gitUsernamePassword` (Git plugin) gives `git` the credential over HTTPS, which the checkout credentials do not: without it, a private remote fails the fetch before `release.sh`, or publishes and then fails to push the tag. With an SSH remote, use `sshagent(['organization-git'])` (SSH Agent plugin) instead, with `organization-git` an SSH key that may push.

The `when` only skips the stage: in a Multibranch Pipeline, every branch's Jenkinsfile runs in the same folder and can use a credential of that folder, so a pushed branch could read `organization-repository`. To keep it to `main`, release from a separate Pipeline job from SCM that builds `main` only, in a folder of its own that holds the two credentials, and keep the Multibranch Pipeline, without them, for the builds. The hand-over and the README say so.

## Check the pipelines

After filling the templates, in step 7, parse each YAML pipeline and check that every `script`, `before_script` and `after_script` line (GitLab) and every `run` (GitHub Actions) is a string. A parse alone does not catch an unquoted `: `, which parses as a mapping:

```bash
ruby -ryaml -e '
  bad = []
  check = lambda do |node, path|
    case node
    when Hash
      node.each do |key, value|
        if %w[script before_script after_script run].include?(key.to_s)
          (value.is_a?(Array) ? value : [value]).each_with_index { |line, i| bad << "#{path}#{key}[#{i}]" unless line.is_a?(String) }
        else
          check.(value, "#{path}#{key}.")
        end
      end
    when Array
      node.each_with_index { |value, i| check.(value, "#{path}#{i}.") }
    end
  end
  ARGV.each { |file| check.(YAML.safe_load(File.read(file), aliases: true), "#{file}: ") }
  puts bad
  exit(bad.empty? ? 0 : 1)
' <pipeline files>
```

It prints nothing and exits 0, or names each line that is not a string. Without Ruby, run the same check with another YAML parser (Python with PyYAML, `yq`); with none, report the pipelines as not parsed. The Jenkinsfile is Groovy: not checked.

## Other providers

Write no pipeline. The README's "Releasing" section gives the steps: run `./release.sh` with `<USERNAME_ENV>` and `<PASSWORD_ENV>` set, then tag the commit `v$(cat release-version.txt)` and push the tag.
