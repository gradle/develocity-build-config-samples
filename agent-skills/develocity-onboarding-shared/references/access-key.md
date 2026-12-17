# Access keys

Two keys are involved, and they never mix: the user's own key, on this machine, and the key CI uses, in a CI secret.

## The user's key

The build tools and `scripts/develocity-api.sh` look for it, for the server's host, in this order:

1. the `DEVELOCITY_ACCESS_KEY` environment variable: `host=key` entries separated by `;`, where several hosts can share a key (`host1,host2=key`);
2. the Gradle keys file: `${GRADLE_USER_HOME:-$HOME/.gradle}/develocity/keys.properties`;
3. the Maven keys file: `$HOME/.m2/.develocity/keys.properties`;
4. their Gradle Enterprise predecessors, which the build tools still read: `GRADLE_ENTERPRISE_ACCESS_KEY`, `${GRADLE_USER_HOME:-$HOME/.gradle}/enterprise/keys.properties` and `$HOME/.m2/.gradle-enterprise/keys.properties`.

The keys files hold one `host=key` entry per line.

To provision one, the user runs, in the project:

- Gradle: `./gradlew provisionDevelocityAccessKey`
- Maven: `./mvnw com.gradle:develocity-maven-extension:provision-access-key` (`mvn` without a wrapper)

Both open the server in a browser and write the key to the tool's keys file. Otherwise the user creates one on the server (My settings, Access keys) and adds it to a keys file or to `DEVELOCITY_ACCESS_KEY`. A key gets the permissions of its user: an administrator grants the missing ones.

Never ask for a key, print it (even partly), write it to a file, log it or commit it, and never read a keys file except through `scripts/develocity-api.sh`.

## The CI key

CI gets its key from a secret exposed to the build as `DEVELOCITY_ACCESS_KEY`, with the value `<server host>=<key>` (the bare key for Bazel). The skills never create the secret, never read it and never ask for its value: they say in the pull request which secret is needed, with which format and which permissions, and where to get a key.

A missing CI key must never fail a build. The Gradle plugin, the Maven extension and the sbt plugin warn and go on; a configuration a skill adds must degrade the same way. The first pull request run usually has no secret yet: that run is the proof.
