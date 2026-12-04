# sbt: `build.sbt`

## Connected

`addSbtPlugin("com.gradle" % "sbt-develocity" % …)` in `project/plugins.sbt`, and
`develocityConfiguration` in `build.sbt`.

## Current state

| Found | Means |
| --- | --- |
| `.withBuildCache(...)` with local and remote `.withEnabled(false)` | what `develocity-onboarding` writes: the normal case |
| No build cache configuration | the plugin's defaults: local cache on, remote read on, nothing stored remotely. Also normal |
| A remote `.withStoreEnabled(...)`, or `BuildCache(...)` in a `develocityConfiguration :=` assignment | the Develocity cache is already configured: review it |

## Configuration

```scala
val isCI = sys.env.contains("<CI_VAR>")
val hasAccessKey = sys.env.get("DEVELOCITY_ACCESS_KEY").exists(_.nonEmpty)

ThisBuild / develocityConfiguration ~= { previous =>
  previous
    .withBuildCache(
      previous.buildCache
        .withLocal(previous.buildCache.local.withEnabled(true))
        .withRemote(
          previous.buildCache.remote
            .withEnabled(true)
            .withStoreEnabled(isCI && hasAccessKey)))
}
```

With several CI providers: `val isCI = Seq("A", "B").exists(sys.env.contains)`.

With Develocity Edge, add `.withEdgeDiscovery(true)` to `previous.server` (plugin 1.3 or later).
A build that already uses a Build Cache Node keeps its URL on the remote, before
`.withEnabled(true)`:

```scala
            .withServer(
              previous.buildCache.remote.server
                .withUrl(url("https://<node host>/cache/")))
```

## Merging

Change the `.withBuildCache(...)` call `develocity-onboarding` wrote, in the existing
`develocityConfiguration ~=` block, rather than adding a second block. Reuse its `isCI` value; add
`hasAccessKey` next to it. Use `~=`, never `:=`, which replaces the whole configuration.

## Checks

| Check | Command | Expect |
| --- | --- | --- |
| Loads | `sbt about` | succeeds |
| Fork-like CI build | `<CI_VAR>=1 DEVELOCITY_ACCESS_KEY= sbt "print develocityConfiguration"` | `RemoteBuildCacheImpl(true,false,…)`: enabled, store off |
| CI build | `<CI_VAR>=1 DEVELOCITY_ACCESS_KEY=<server host>=dummy sbt "print develocityConfiguration"` | `RemoteBuildCacheImpl(true,true,…)`: enabled, store on |

Hits are checked on CI (`references/verification.md`).
