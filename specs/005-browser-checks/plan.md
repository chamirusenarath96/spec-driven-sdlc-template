# Implementation Plan: Try the app in a browser and attach pictures

**Issue**: #23 | **Date**: 2026-12-26 | **Spec**: [spec.md](spec.md)

## Summary

The starter gets Playwright tests. `ci.yml` gets the job `browser`, which runs them
with a read-only token, and the job `pictures`, which publishes the result as one
comment. Pictures are kept on a separate branch, `pr-pictures`, that is never merged.

## Technical Context

- **Tests**: Playwright (`@playwright/test`), in `tests/browser/*.spec.ts`. Vitest runs only `*.test.*`, so neither runs the other's files
- **Scripts**: bash + jq + `gh`, in the style of `costs.sh`
- **Results**: Playwright's JSON report and its attached pictures, in `browser-results/`

## Research

- GitHub's own upload (`gh pr comment --attach`, since [gh 2.99](https://github.com/cli/cli/releases/tag/v2.99.0)) is [reported to refuse the token that workflows get](https://github.com/orgs/community/discussions/205787). It would need a personal token as a new secret.
- A workflow can't show pictures of a downloadable run result inside a comment.
- Pushes with the workflow's own token start no other workflow, which covers a part of FR-008.
- Vercel builds every branch. A `vercel.json` with [`git.deploymentEnabled`](https://vercel.com/docs/project-configuration/git-configuration) set to `false` on `pr-pictures` stops that.

Not confirmed, to be checked in the demo project: that Vercel respects this file on
the first push of the branch, and that the pictures show inside a comment of a
private repo.

## Decisions

| Decision | Why | Not chosen |
|---|---|---|
| Playwright | Pictures, video and starting the app are built in | Cypress: heavier. Own script: more code |
| Branch `pr-pictures`, one folder per pull request, always a single commit | No new secret or service, and the repo stays small | A picture host: a new service that sees the app |
| Two jobs | Code from a pull request never runs with a token that can write | One job with write access |
| Pages at two widths | The smallest phone WCAG asks for, and a laptop | More sizes: longer runs, longer comments |
| Skip when only documents, specs or workflows changed | Saves minutes | `paths` filter: a required check would then wait forever |

The job `pictures` runs one at a time. It rebuilds the branch as one commit and
pushes only if nobody changed the branch meanwhile, else it tries again. A daily run
removes folders of closed pull requests.

## Constitution Check

| Principle | Result |
|---|---|
| I. Spec before code | Pass |
| II. People decide | Pass: a person reviews and merges |
| III. Tests prove it | Pass: scripts with made-up results and a fake `gh`, browser tests by breaking the starter. Story 3, scenarios 1 and 2 are instructions to agents. Manual check in the later demo project, because a run costs credits |
| IV. Safe and private | Pass: only real PNG files with checked names, sizes and number are published. `contents: write` and `pull-requests: write` only in `pictures`, which runs no code of the pull request |
| V. Simple and in scope | Pass. New dependency `@playwright/test`, only in the optional starter. Cost: $0; a private repo uses about 3 to 5 Actions minutes per pull request update |

## Files

```text
starters/nextjs/playwright.config.ts, tests/browser/*.spec.ts, package.json
.github/scripts/app-checks.sh             new command `browser`
.github/scripts/pr-pictures.sh            check, publish, comment, clean up
.github/scripts/test-pr-pictures.sh       the tests
.github/workflows/ci.yml                  jobs `browser` and `pictures`
.github/workflows/pr-pictures-cleanup.yml daily clean-up, with a `P3` failure issue
.github/workflows/agent-dev.md, agent-review.md, their personas and compiled files
.github/workflows/scripts-test.yml, .gitignore
README.md, docs/TESTING.md, docs/SETUP.md, docs/WORKFLOWS.md, docs/LABELS.md
```

## Undo

Remove the two jobs and the clean-up workflow, then delete the branch `pr-pictures`.
