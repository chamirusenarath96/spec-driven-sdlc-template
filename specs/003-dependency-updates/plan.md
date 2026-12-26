# Implementation Plan: Automatic dependency updates

**Issue**: #20 | **Date**: 2026-12-26 | **Spec**: [spec.md](spec.md)

## Summary

Add `.github/dependabot.yml`, make `roadmap.sh` ignore Dependabot, and add a small
check that stops a Dependabot pull request from changing compiled files.

## Technical Context

- **Tool**: GitHub's Dependabot, already part of GitHub
- **Language**: YAML, plus bash + jq in `roadmap.sh`

## Research

- **Confirmed bug:** `roadmap.sh normalize-prs` given a `dependabot[bot]` pull request with "Fixes #2" returns `"build":[2]`. It never looks at who opened it.
- `exclude-paths`, `cooldown`, `groups` and several `directories` are documented [Dependabot options](https://docs.github.com/en/code-security/reference/supply-chain-security/dependabot-options-reference). `cooldown` does not delay security updates.
- For GitHub Actions, directory `/` covers `.github/workflows` and an `action.yml` in the root. Composite actions in `.github/actions/` must be listed.
- `gh aw compile` adds the `github/gh-aw-actions/*` ignore rule itself once this file exists, so it is committed as the compiler writes it.
- **Not certain:** the documentation gives no example of `exclude-paths` for GitHub Actions. That is why story 3 also has a check, which works either way.
- Dependabot's runs get a read-only token by default and no Actions secrets. The Review Agent starts only for `agent-generated` or `feat: ` pull requests, so update titles use the prefix `chore`.

## Decisions

| Decision | Why | Not chosen |
|---|---|---|
| Dependabot | Free, no app or key to add | Renovate: more options, but another app with write access |
| Ignore by author (`dependabot[bot]`) | Can't be faked through text | Cleaning the text: easy to get wrong |
| A person merges | Project rules | Merging small updates automatically |

## Constitution Check

| Principle | Result |
|---|---|
| I. Spec before code | Pass |
| II. People decide | Pass: a person merges every update |
| III. Tests prove it | Pass for the configuration, the roadmap and the check. What Dependabot itself does can only be seen on GitHub: manual check of the first weekly pull requests (story 1, scenarios 1 and 2; story 3, scenario 1) |
| IV. Safe and private | Pass: 7 days of waiting lowers the risk of a bad release. No new right or secret |
| V. Simple and in scope | Pass: $0 a month |

## Files

```text
.github/dependabot.yml
.github/scripts/roadmap.sh            ignore Dependabot in normalize-prs
.github/scripts/test-roadmap.sh       new cases
.github/scripts/test-dependabot.sh    checks the configuration and the lock file rule
.github/scripts/no-lock-edits.sh      the check
.github/workflows/scripts-test.yml    runs both for the files they protect
docs/WORKFLOWS.md, docs/SETUP.md, docs/ROADMAP.md
```

Building this before #18 is possible. The starter's folder is then added with #18.

## Undo

Delete `.github/dependabot.yml`. The roadmap fix stays.
