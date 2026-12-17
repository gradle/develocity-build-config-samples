> _This repository is maintained by the Develocity Solutions team, as one of several publicly available repositories:_
> - _[Android Cache Fix Gradle Plugin][android-cache-fix-plugin]_
> - _[Common Custom User Data Gradle Plugin][ccud-gradle-plugin]_
> - _[Common Custom User Data Maven Extension][ccud-maven-extension]_
> - _[Common Custom User Data sbt Plugin][ccud-sbt-plugin]_
> - _[Develocity Build Configuration Samples][develocity-build-config-samples] (this repository)_
> - _[Develocity Build Validation Scripts][develocity-build-validation-scripts]_
> - _[Develocity Open Source Projects][develocity-oss-projects]_
> - _[Quarkus Build Caching Extension][quarkus-build-caching-extension]_

# Develocity Build Configuration Samples

[![Revved up by Develocity](https://img.shields.io/badge/Revved%20up%20by-Develocity-06A0CE?logo=Gradle&labelColor=02303A)](https://solutions.develocity.cloud/scans)

This repository contains samples that demonstrate how to customize and optimize your Develocity build configuration using Gradle or Maven.

The samples aim to demonstrate customizations, optimizations, API usages, as well as patterns for applying and reusing Develocity build configuration across multiple projects.

## Samples

The samples can be grouped into the following categories:

 - Configuration snippets to capture additional data in build scans
 - Configuration snippets to optimize build performance
 - Template projects for Gradle and Maven when using Develocity
 - Scripts and code to apply and reuse Develocity across multiple projects and build tools

## Agent skills

[`develocity-onboarding`](agent-skills/develocity-onboarding) is an [agent skill][agent-skills] that opens a pull request to onboard a repository to Develocity Build Scans. See its [README](agent-skills/develocity-onboarding/README.md) for installation and usage.

[`develocity-onboarding-build-cache`](agent-skills/develocity-onboarding-build-cache) is an [agent skill][agent-skills] that opens a pull request to turn on the Develocity Build Cache for a repository already onboarded to Develocity, and verifies that the remote cache is filled and hit. See its [README](agent-skills/develocity-onboarding-build-cache/README.md) for installation and usage.

[`develocity-onboarding-artifact-setup-cache`](agent-skills/develocity-onboarding-artifact-setup-cache) is an [agent skill][agent-skills] that opens a pull request to turn on the Develocity Artifact Cache and Setup Cache in CI, on GitHub Actions, Jenkins, GitLab CI/CD or any other CI, for Gradle, Maven, npm and Docker among other tools, and verifies that the caches are populated and hit. See its [README](agent-skills/develocity-onboarding-artifact-setup-cache/README.md) for installation and usage.

[`develocity-onboarding-convention-plugin`](agent-skills/develocity-onboarding-convention-plugin) is an [agent skill][agent-skills] that creates an organization's Develocity convention Gradle plugin, Maven extension, or both, as a project ready to push to its source control. See its [README](agent-skills/develocity-onboarding-convention-plugin/README.md) for installation and usage.

[`develocity-onboarding-predictive-test-selection`](agent-skills/develocity-onboarding-predictive-test-selection) is an [agent skill][agent-skills] that prepares a Gradle or Maven repository already onboarded to Develocity for Predictive Test Selection (PTS), and opens a pull request that turns it on for local and pull request builds, on the tests the build controls. The PTS Simulator's numbers show how much it will do for each task. See its [README](agent-skills/develocity-onboarding-predictive-test-selection/README.md) for installation and usage.

[`develocity-onboarding-test-retry`](agent-skills/develocity-onboarding-test-retry) is an [agent skill][agent-skills] that opens a pull request to enable test retry on a repository already onboarded to Develocity, so flaky tests show up there. See its [README](agent-skills/develocity-onboarding-test-retry/README.md) for installation and usage.

[`develocity-onboarding-test-distribution`](agent-skills/develocity-onboarding-test-distribution) enables Test Distribution on a Gradle or Maven project already connected to Develocity, and opens a pull request. See its [README](agent-skills/develocity-onboarding-test-distribution/README.md).

The skills share [`develocity-onboarding-shared`](agent-skills/develocity-onboarding-shared), which must be installed next to them. [`agent-skills/README.md`](agent-skills/README.md) installs them all at once.

## Learn more

Visit our website to learn more about [Develocity][develocity].

## License

The Develocity build configuration samples are open-source software released under the [Apache 2.0 License][apache-license].

[android-cache-fix-plugin]: https://github.com/gradle/android-cache-fix-gradle-plugin
[ccud-gradle-plugin]: https://github.com/gradle/common-custom-user-data-gradle-plugin
[ccud-maven-extension]: https://github.com/gradle/common-custom-user-data-maven-extension
[ccud-sbt-plugin]: https://github.com/gradle/common-custom-user-data-sbt-plugin
[develocity-build-config-samples]: https://github.com/gradle/develocity-build-config-samples
[develocity-build-validation-scripts]: https://github.com/gradle/develocity-build-validation-scripts
[develocity-oss-projects]: https://github.com/gradle/develocity-oss-projects
[quarkus-build-caching-extension]: https://github.com/gradle/quarkus-build-caching-extension
[develocity]: https://develocity.ai
[agent-skills]: https://agentskills.io
[apache-license]: https://www.apache.org/licenses/LICENSE-2.0.html
