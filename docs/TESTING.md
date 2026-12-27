# Testing

To test this template's GitHub Actions workflows (CI, Slack, agents, security
scan), see [TESTING_WORKFLOWS.md](TESTING_WORKFLOWS.md). This file is for your
application's own tests.

## The starter app

| | |
|---|---|
| Where | `tests/`, one file per area, named `*.test.tsx` |
| Tools | Vitest and Testing Library |
| Run everything the check runs | `npm run lint && npm run typecheck && npm test && npm run build` |
| Watch while you work | `npx vitest` |
| Try it in a browser | `npm run test:browser:setup` once, then `npm run build && npm run test:browser` |

## What the `test` check needs

`ci.yml` runs `.github/scripts/app-checks.sh`, which installs the app with
`npm ci` and runs its commands `lint`, `typecheck`, `test` and `build`. The check
fails if one of them fails or is missing, or if no test ran.

The numbers in Slack come from files your `test` command writes:

- `test-results.json` (required): the JSON report of Vitest or Jest, with
  `numPassedTests`, `numFailedTests` and `numTotalTests`.
- `coverage/coverage-summary.json` (optional): the `json-summary` report.

## Browser tests

On a pull request that changes the app, the check `browser` builds it, starts it and
runs the tests in `tests/browser/*.spec.ts` with [Playwright](https://playwright.dev)
in Chromium, at 320 and 1280 pixels wide. It uses no AI. A test also fails when the
page throws an error.

One comment on the pull request then lists each test with a picture of the screen at
its end. It shows only what has a browser test. Failed tests have a video in the run,
kept for 7 days. Pull requests from forks and Dependabot get no comment; download the
pictures from the run.

- Import `test` and `expect` from `./test`, not from Playwright.
- Start the name with the number of the scenario in the spec: "US1-2 shows the error".
- End the test on the screen the reviewer should see.
- **Use made-up data only.** In a public repo, everybody can see the pictures.

At most 20 pictures of up to 1 MB are shown. They are on the branch `pr-pictures`,
which is never merged, and are removed within a day after the pull request is closed.

**With another app:** give `package.json` the command `test:browser`, which writes
Playwright's JSON report to `browser-results/results.json` and its files to
`browser-results/files/`, and `test:browser:setup` to install the browser. Without
`test:browser` the check passes with the notice "No browser tests".

## Bug fixes

A pull request that closes an issue with the label `bug` needs a test that fails
without the fix. The check `bug-proof` proves it, without AI: it takes the app from
before the pull request, adds only the pull request's tests, and runs the changed ones.

| The check says | Means |
|---|---|
| Passed, with the names of the tests | They fail on the old code, so they show the bug |
| Passed, with a warning | The run failed before a test ran, for example because the test needs a file the fix adds. Look at the test yourself |
| Failed: "does not prove the fix" | The test also passes on the old code |
| Failed: "No test was added or changed" | Add one |
| "No app code changed" | The fix is in a workflow or a script. Show in the pull request how the test fails without it |
| "Not a bug fix" | The pull request closes no issue with `bug` |

It runs the changed `*.test.*` and `*.spec.*` files, and those in a folder `browser`
with `test:browser`, if no unit test proves the bug. **With another app**, the command
`test` must accept file names after `--` and write `test-results.json` as above. The
same check makes sure that a one-page bug spec has all its parts. It doesn't have to
pass before merging unless you add it to the required checks. When you change the
text of a pull request, run the check again.

## Keep this file up to date

Change the table above when your project does something else, and add:

- Which levels exist (unit, integration, end-to-end) and when each is needed. The
  Dev Agent matches a spec's tests against this.
- Coverage you expect, if any.
- Migrations or test data that tests need.

## Why this file exists separately from ARCHITECTURE.md

The Dev Agent (`.claude/agents/dev-agent.md`) is instructed to "run the full
test suite and linter locally before opening a PR" — it needs one canonical,
short place to learn how, rather than re-deriving it from `ci.yml` or
guessing. Keep this file in sync with `ci.yml`'s actual test step.
