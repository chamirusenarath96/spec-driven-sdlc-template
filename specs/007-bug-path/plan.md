# Implementation Plan: Short path for bugs

**Issue**: #24 | **Date**: 2026-12-27 | **Spec**: [spec.md](spec.md)

## Summary

The label `bug` makes the Research Agent write one page and the Dev Agent work from
it. Two plain scripts check the page and prove the fix. The roadmap stays unchanged,
because a bug page lives in `specs/NNN-slug/spec.md` like every spec.

## Technical Context

- **Scripts**: bash and `gh`, in the style of `app-checks.sh`
- **Where the app is**: found the same way as `app-checks.sh` does
- **Test files**: `tests/**`, `*.test.*` and `*.spec.*`

## Research

- `roadmap.sh` finds a spec by "Spec for #N" in its pull request, so it needs no change.
- Failure issues already carry `bug`, but no status label. The roadmap ignores them until a person adds one.
- Kiro has a similar short [bug spec](https://kiro.dev/blog/specs-bugfix-and-design-first/) next to its feature specs.
- Most of a run's cost is reading, not writing (see [docs/COSTS.md](../../docs/COSTS.md)). So the instructions for bugs also skip the plan and task steps, not only their files.

## Decisions

| Decision | Why | Not chosen |
|---|---|---|
| Same file name, `spec.md` | Approval, labels and links keep working | `bug.md`: every script and agent would have to learn it |
| Same two agents with a branch in their instructions | Nothing new to set up or pay for | A Bug Agent: more instructions to keep in step |
| Run the new tests on the old code | Proves the rule instead of trusting a sentence | Asking the Review Agent: costs credits and can be wrong |
| Label decides, not the agent | The person who reports knows, and it can be corrected | Letting an agent sort issues |

## Constitution Check

| Principle | Result |
|---|---|
| I. Spec before code | Pass: fixes that restore agreed behaviour are allowed without a full spec. The page must name where it was agreed; anything else takes the full path |
| II. People decide | Pass: same approval, same merge |
| III. Tests prove it | Pass: both scripts with made-up projects and a fake `gh`. The agents' instructions can't be tested without a paid run. Manual check in the demo project: one bug from form to merge, and one "bug" that is really a feature |
| IV. Safe and private | Pass: no write token or secret where the pull request's code runs |
| V. Simple and in scope | Pass: no new dependency or service. Cost: $0 a month; a private repo uses 1 to 3 more Actions minutes per bug fix |

## Files

```text
.github/ISSUE_TEMPLATE/bug.yml
.specify/templates/bug-template.md
.github/scripts/bug-path.sh               check-page, proof
.github/scripts/test-bug-path.sh          the tests
.github/workflows/ci.yml                  job `bug-proof`, which also checks the page
.github/workflows/agent-research.md, agent-dev.md, their personas and compiled files
.github/workflows/scripts-test.yml
README.md, CLAUDE.md, docs/ROADMAP.md, docs/LABELS.md, docs/TESTING.md, docs/COSTS.md
```

## Undo

Revert the pull request. Bug pages already written stay valid as documents.
