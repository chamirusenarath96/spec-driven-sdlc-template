# Implementation Plan: Real tests, build and preview site

**Issue**: #18 | **Date**: 2026-12-26 | **Spec**: [spec.md](spec.md) | **Design**: [ux.md](ux.md)

## Summary

`ci.yml` calls a small script that finds the app and runs its four commands. An
optional Next.js starter sits in `starters/nextjs` and is what the template's own
check tests. Vercel's GitHub app builds the previews; `deploy.yml` only reports
what Vercel did.

## Technical Context

- **Scripts**: bash + jq, as the rest of `.github/scripts/`
- **Starter**: Next.js 16, TypeScript, Tailwind, shadcn/ui, ESLint, Vitest with Testing Library, npm. Exact versions are pinned in its lock file, using the newest ones that work together.
- **Node**: 22 in CI, set in the starter's `.nvmrc`
- **Hosting**: Vercel through its GitHub app

## Decisions

| Decision | Why | Not chosen |
|---|---|---|
| Starter in `starters/`, copied by a command | The project rules say the template fixes no stack | App in the root: needs a rule change, and others must remove it |
| Contract is four `package.json` commands | Any JavaScript stack works unchanged. Another language replaces one step | Detecting every language: a lot of code for a guess |
| Vercel's GitHub app | Previews on every pull request with no token in GitHub | Vercel CLI in Actions: needs a token |
| `deploy.yml` listens to `repository_dispatch` (`vercel.deployment.success`, `.error`, `.failed`), for production only | Vercel's documentation recommends it, and it carries the address and environment | `deployment_status`: older, per Vercel's own migration guide |

The payload comes from outside: it is passed through environment variables, never
placed in a script, and the address must start with `https://`.

Sources: [Vercel for GitHub](https://vercel.com/docs/git/vercel-for-github).

## Constitution Check

| Principle | Result |
|---|---|
| I. Spec before code | Pass: every requirement can be answered yes or no |
| II. People decide | Pass: merging stays with a person |
| III. Tests prove it | Pass, except story 3 scenario 1, which Vercel provides. Manual check: connect a repo, open a pull request, open its link. Done in the later demo project |
| IV. Safe and private | Pass: read-only token for the check, `issues: write` only in the job that files the issue, no secret |
| V. Simple and in scope | Pass. New dependencies live only in the optional starter. Running cost: $0 for personal use on Vercel's free plan |

## Files

```text
starters/nextjs/                      the starter, with its tests
.github/scripts/app-checks.sh         find the app, run the commands, write the numbers
.github/scripts/use-starter.sh        copy the starter to the root
.github/scripts/test-app-checks.sh    tests of both scripts, with small fake apps
.github/workflows/ci.yml              uses app-checks.sh
.github/workflows/deploy.yml          reports Vercel's result
.github/workflows/scripts-test.yml    runs the new test
README.md, docs/SETUP.md, docs/TESTING.md, docs/ARCHITECTURE.md, docs/WORKFLOWS.md, docs/TESTING_WORKFLOWS.md
```

`scripts-test.yml` does not watch `ci.yml` or `deploy.yml` today; both are added.

## Undo

Revert the pull request. In a project: remove the Vercel connection, or roll back
to the previous deployment in Vercel.
