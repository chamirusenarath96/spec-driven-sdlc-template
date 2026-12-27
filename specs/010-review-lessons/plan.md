# Implementation Plan: Remember lessons from reviews

**Issue**: #27 | **Date**: 2026-12-27 | **Spec**: [spec.md](spec.md)

## Summary

A script collects people's review comments. The Claude Code skill `/lessons` looks for
repeats and proposes rules in `docs/LESSONS.md` through a pull request. A check keeps
the list short. The agents get one line in their instructions: read it.

## Technical Context

- **Script**: bash, jq and `gh api`, in the style of `costs.sh`
- **List**: Markdown, one line per lesson: `- Do this. (#12, #15)`
- **Closed proposals**: found through the pull requests of the command, which carry a hidden mark with the comments they used

## Research

- Review comments, reviews and normal comments of a pull request are three different lists in GitHub's API; all three are read.
- GitHub's `author_association` on a comment doesn't tell read from write access. `roadmap.sh` already asks for a person's role, and the script does the same.
- Reading instructions and files is about half of a run's cost (see [docs/COSTS.md](../../docs/COSTS.md)), so the length has a hard limit.

## Decisions

| Decision | Why | Not chosen |
|---|---|---|
| Two different pull requests | "Again" in the issue. One comment may be about one case only | Every correction: a long list in a week |
| Run by hand | No credits; the person sees the reasons | After every merge: a paid run that mostly finds nothing |
| A file of its own | Easy to limit and check | Into the project rules: they need a decision and a version. Into `CLAUDE.md`: Copilot agents don't all read it |
| Only people's comments | A bot repeating itself must not teach the other bots | Counting the Review Agent: may come later as its own item |

## Constitution Check

| Principle | Result |
|---|---|
| I. Spec before code | Pass |
| II. People decide | Pass: a person merges each change of the list. Lessons can't weaken checks or approvals |
| III. Tests prove it | Pass: collecting and checking with made-up data and a fake `gh`, and that every agent's instructions name the file. Which repeats the command finds can't be tested by a script. Manual check in the demo project: two pull requests with the same correction, one with an order hidden in a comment |
| IV. Safe and private | Pass: comments are untrusted, only from people with write access, and reviewed again as a rule before merging |
| V. Simple and in scope | Pass: no new dependency or service. Cost: $0 a month; each agent run reads at most about 1,700 tokens more |

## Files

```text
docs/LESSONS.md
.claude/skills/lessons/SKILL.md
.github/scripts/lessons.sh          collect, check
.github/scripts/test-lessons.sh     the tests
.github/workflows/ci.yml            a step in the job `test`: the check of the list
.github/workflows/agent-research.md, agent-ux.md, agent-dev.md, agent-review.md, agent-fix.md and compiled files
.github/workflows/scripts-test.yml
README.md, CLAUDE.md, docs/AGENTS.md, docs/CODE_REVIEW.md, docs/COSTS.md
```

## Undo

Empty `docs/LESSONS.md`, or revert the pull request and compile the agents again.
