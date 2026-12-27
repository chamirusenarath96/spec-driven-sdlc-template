# Implementation Plan: Split a big idea into ordered issues

**Issue**: #25 | **Date**: 2026-12-27 | **Spec**: [spec.md](spec.md)

## Summary

A Claude Code skill, `/split-idea`, writes `docs/plans/<slug>.md` and opens a pull
request. A script checks the file there. After the merge the same script creates the
issues.

## Technical Context

- **Script**: Python 3 without packages, like `skills.py`; `gh api` for GitHub
- **Plan file**: Markdown, one `## 1. Title` section per item with fixed lines:

```text
## 2. Sign in with email
**Existing issue:**
**Priority:** high
**Order:** 2
**Needs first:** 1, #12

### What's needed
### Known constraints
```

`1` is item 1 of this plan and `#12` is an issue that already exists.

## Research

- The roadmap reads `Needs first` as issue numbers only and asks about any other text, so items must be created in order and their numbers filled in.
- Actions done with a workflow's own token start no other workflow. The new issues appear in the roadmap with its daily run, and as an `idea` nothing starts anyway.
- GitHub's search can lag behind new issues, so the script reads the list of issues instead.

## Decisions

| Decision | Why | Not chosen |
|---|---|---|
| Accepting means merging a file | You can edit, reorder and delete items before you accept, and GitHub records who did | A comment with "yes": hard to change, and a script would have to judge who wrote it |
| Run by hand in a session | No credits, and the questions are a conversation | A Copilot agent: credits per idea, and answers through comments |
| Readable Markdown | It is reviewed by a person | JSON or YAML: easier for the script, harder to read |
| Existing issues are only linked | An issue may already be edited or approved | Updating them: could change something that was decided |

## Constitution Check

| Principle | Result |
|---|---|
| I. Spec before code | Pass: items are ideas; each still gets its own spec |
| II. People decide | Pass: a person merges the plan and moves each issue on |
| III. Tests prove it | Pass: checking and creating with made-up plans and a fake `gh`. Which items the command proposes can't be tested by a script. Manual check in the demo project: split one real idea that partly exists already |
| IV. Safe and private | Pass: `issues: write` and `pull-requests: write` only in the workflow after the merge; text is untrusted; warning for public repos |
| V. Simple and in scope | Pass: no new dependency or service. Cost: $0 a month and no AI credits |

## Files

```text
.claude/skills/split-idea/SKILL.md
docs/plans/README.md
.github/scripts/plan-issues.py        check, create
.github/scripts/test-plan-issues.py   the tests
.github/workflows/plan-issues.yml     check on pull requests, create after the merge, by hand
.github/workflows/scripts-test.yml
README.md, CLAUDE.md, docs/ROADMAP.md, docs/WORKFLOWS.md, docs/AGENTS.md
```

## Undo

Revert the pull request. Issues already created stay; close the ones you don't want
as `dropped`.
