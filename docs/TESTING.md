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

## What the `test` check needs

`ci.yml` runs `.github/scripts/app-checks.sh`, which installs the app with
`npm ci` and runs its commands `lint`, `typecheck`, `test` and `build`. The check
fails if one of them fails or is missing, or if no test ran.

The numbers in Slack come from files your `test` command writes:

- `test-results.json` (required): the JSON report of Vitest or Jest, with
  `numPassedTests`, `numFailedTests` and `numTotalTests`.
- `coverage/coverage-summary.json` (optional): the `json-summary` report.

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
