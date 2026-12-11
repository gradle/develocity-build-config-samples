# npm

Manual: https://docs.develocity.ai/npm/current/npm-agent/#viewing_test_results

The agent has no retry of its own: it reports the retries of the test runner. A test that fails, then passes, is FLAKY.

## Connected to Develocity

`@gradle-tech/develocity-agent` is a dependency, `develocity.config.js` (or `.cjs`) sets a server URL, and the runner has the Develocity reporter (`jest-reporter`, `mocha-reporter` or `cypress-reporter`). Without the reporter, no test result reaches Develocity: point to the `develocity-onboarding` skill.

## Minimum versions

| Runner  | Minimum version |
| ------- | --------------- |
| Jest    | 29.6            |
| Mocha   | 7.0.1           |
| Cypress | 13.17.0         |

Vitest, Playwright, `node:test` and others: the agent does not capture their results, so retries would not show up in Develocity. Skip them and say so.

Fail on flaky tests: Jest and Mocha cannot fail a test that passes on retry. Say so when it is asked for. Cypress 13.4+ can, untested so far: say so in the pull request. Its `retries`, instead of the Cypress configuration below:

```js
retries: {
  runMode: process.env['<CI_VAR>'] !== undefined,
  openMode: false,
  experimentalStrategy: 'detect-flake-but-always-fail',
  experimentalOptions: { maxRetries: 2, stopIfAnyPassed: true },
},
```

## Existing retry mechanisms

A build with any of these is already configured: report it and change nothing (SKILL.md step 3).

- `jest.retryTimes(...)` in a setup file, or in every test file.
- `retries` in a Mocha config, or `--retries` in the test script.
- `retries` in the Cypress config.

Retries on a few known flaky tests (`jest.retryTimes` in one test file, `this.retries(...)` in a test) are not a build-wide retry: configure the tool, leave them alone and mention them in the pull request.
`jest-circus` absent and `testRunner: 'jest-jasmine2'`: `jest.retryTimes` does nothing. Skip Jest and say so.

## Configuration

### Jest

`jest.retryTimes` is called from a file of `setupFilesAfterEnv`. Add it to the existing one, else create `jest.retry.js` next to the Jest config (next to `package.json` when the config is its `jest` key) and list it there (`jest.config.*` or the `jest` key of `package.json`), keeping the existing entries:

```js
if (process.env['<CI_VAR>'] !== undefined) {
  jest.retryTimes(2, { logErrorsBeforeRetry: true });
}
```

```js
setupFilesAfterEnv: ['<rootDir>/jest.retry.js'],
```

`<rootDir>` is the config's directory unless the config sets `rootDir` (e.g. `rootDir: 'src'`, the NestJS default): then give the path from that directory, `'<rootDir>/../jest.retry.js'`, or Jest fails on every run with "Module <rootDir>/jest.retry.js in the setupFilesAfterEnv option was not found".

With a multi-project config (`projects` in the Jest config), the root `setupFilesAfterEnv` does not reach the projects: add the entry to each project that runs tests, with a path that resolves from that project's `rootDir`, e.g. `'<rootDir>/../../jest.retry.js'` for a project in `packages/app`, keeping its existing entries.

In native ES modules, Jest never injects `jest` as a global, whatever `injectGlobals` says: start the file with `import { jest } from '@jest/globals';`. A project is in native ES modules when `package.json` has `"type": "module"` or Jest runs with `--experimental-vm-modules`; with CommonJS around ESM tests, name the file `jest.retry.mjs`. When `@jest/globals` is not a dependency of the project yet, add it to `devDependencies` at the project's Jest version and update the lock file: it only resolves through npm's hoisting otherwise, not with pnpm or Yarn Plug'n'Play. With several CI variables: `['A', 'B'].some(v => process.env[v] !== undefined)`.

### Mocha

In a JavaScript config (`.mocharc.js`, `.mocharc.cjs`):

```js
retries: process.env['<CI_VAR>'] !== undefined ? 2 : 0,
```

A JSON or YAML config cannot read the environment: pass `--retries 2` where CI runs the tests, e.g. `npm test -- --retries 2` in the pipeline, rather than converting the config. CI is then the pipeline itself, not `<CI_VAR>`: say so in the pull request. Verify the CI case with the same flag: `npx mocha --retries 2 --grep 'temporary flaky test' <file>`.

### Cypress

In `cypress.config.*`:

```js
retries: {
  runMode: process.env['<CI_VAR>'] !== undefined ? 2 : 0,
  openMode: 0,
},
```

## Temporary flaky test

Jest or Mocha, next to the existing tests, with the same extension and module style:

```js
let attempts = 0;

test('temporary flaky test', () => {
  attempts++;
  if (attempts === 1) {
    throw new Error('Fails on the first attempt only');
  }
});
```

Mocha uses `it` instead of `test`. The runner retries in the same process, so a counter is enough. Cypress: `if (Cypress.currentRetry === 0) throw new Error(...)` in an `it` of an existing spec folder.

## Verify

Run the test file with the agent, as CI does:

```
<CI_VAR>=true NODE_OPTIONS="$NODE_OPTIONS -r @gradle-tech/develocity-agent/preload" npx jest <path to the temporary test>
env -u <CI_VAR> NODE_OPTIONS="$NODE_OPTIONS -r @gradle-tech/develocity-agent/preload" npx jest <path to the temporary test>
```

(`npx mocha --grep 'temporary flaky test' <file>`, `npx cypress run --spec <file>` for the others. With a `spec` in `.mocharc`, Mocha runs the given file next to the whole suite: `--grep` keeps the exit code about the temporary test.)

Append to `NODE_OPTIONS`, never replace it: when the project's test script sets options (e.g. `--experimental-vm-modules` in native ES modules), add them too, or run the test through that script (`npm test -- <path>`).

The first passes, and the agent prints a Build Scan link where the test is FLAKY. The second fails: no retry. Jest prints `RETRY 1`. Mocha with only the Develocity reporter prints nothing but the link: rely on the exit codes (0 on CI, 1 locally). Do not add `--reporter spec`: it replaces the Develocity reporter, so no Build Scan would be published.

Without an access key, the agent prints a `403` / `AUTHENTICATION_REQUIRED` error instead of the link, and the test result is unchanged: no Build Scan, say so in the pull request.
