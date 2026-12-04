# Maven: `.mvn/develocity.xml`, `.mvn/extensions.xml`

```xml
<backgroundBuildScanUpload>#{env['<CI_VAR>'] == null}</backgroundBuildScanUpload>
```

With several CI providers, `== null` becomes `(env['A'] == null and env['B'] == null)`.

The sample's `isFalse(...)` helper reads the *value* of `CI`; presence is what is wanted, so use the comparison above.

## Build cache off

The extension turns the local cache and remote reads on by default, so replace the sample's
`<buildCache>` block with one that turns both off:

```xml
<buildCache>
  <local>
    <enabled>false</enabled>
  </local>
  <remote>
    <enabled>false</enabled>
  </remote>
</buildCache>
```

The `develocity-onboarding-build-cache` skill turns them on, with the store gate and `clean` in CI.

## Merging

Merge into an existing `.mvn/extensions.xml` rather than overwriting it.
Add `.mvn/.develocity/` to `.gitignore`: this directory must not be checked in.

