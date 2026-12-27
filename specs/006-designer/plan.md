# Implementation Plan: Designer before the spec

**Issue**: #22 | **Date**: 2026-12-27 | **Spec**: [spec.md](spec.md)

## Summary

A Claude Code agent, `designer`, writes designs in a pull request. The roadmap script
learns the label `needs-design` and the words "Design for #N". The Research Agent
turns the merged choice into the `ux.md` that the Dev Agent already builds from.

## Technical Context

- **Agent**: `.claude/agents/designer.md`, called with "Use the designer agent for #12"
- **Designs**: one HTML file each without outside scripts, and PNG pictures at 390 and 1280 pixels
- **Roadmap**: `roadmap.sh`, bash and jq, with its tests next to it

## Research

- Claude Code finds project agents in [`.claude/agents/`](https://code.claude.com/docs/en/sub-agents). An agent file can load a skill's full text at the start with `skills:`.
- The design skills are not in the repo: `skills.py install` fetches the pinned versions and checks them. So the agent installs and reads them itself; a missing skill in `skills:` would go unnoticed.
- The trigger of the UX Agent looks for `UI/UX design: required`. The new line `UI/UX design: done` does not match it.
- The owner's own design template is the starting point for the agent's text. Its scheduled run is left out, because the template's agents stay where they are for now.

## Decisions

| Decision | Why | Not chosen |
|---|---|---|
| Run by hand in a session | No credits, and choosing a design is a conversation | A Copilot workflow: credits per design, no browser to check the pages. A scheduled run: may come later |
| The merge is the choice | GitHub checks who merges, and the files are then on `main`, where the Research Agent reads them | Reading "Use B" from comments: a script would have to judge who wrote what and what was meant |
| One label, `needs-design` | The roadmap only has to know "wait" or "go on" | Four labels as in the owner's template: more to keep right |
| The Research Agent writes `ux.md` | The Dev and Review Agents, and the project rules, stay as they are | A new design file they all would have to learn |
| No UI/UX Pro Max skill | Its package names two licences, one of them non-commercial | Adding it unchecked |

## Constitution Check

| Principle | Result |
|---|---|
| I. Spec before code | Pass: a design is a document, not code |
| II. People decide | Pass: only a maintainer's merge counts |
| III. Tests prove it | Pass: the roadmap and the UX trigger with made-up data. What the designer and the Research Agent write can't be tested by a script. Manual check in the demo project: one item from design to build, following the scenarios of stories 1 and 3 |
| IV. Safe and private | Pass: pinned skills only, references are untrusted, sample data only |
| V. Simple and in scope | Pass: no new dependency or service. Cost: $0 a month and no AI credits; a run uses the person's own Claude plan |

## Files

```text
.claude/agents/designer.md
docs/design/README.md, docs/design/_decision.md
.github/scripts/roadmap.sh, test-roadmap.sh
.github/scripts/ux-needed.sh, test-ux-needed.sh   moved out of agent-ux-trigger.yml, so it can be tested
.github/workflows/agent-ux-trigger.yml
.github/workflows/agent-research.md, its persona and compiled file
.github/workflows/setup-labels.yml, scripts-test.yml
README.md, CLAUDE.md, docs/AGENTS.md, docs/ROADMAP.md, docs/LABELS.md
```

## Undo

Remove the label `needs-design` from open issues, then revert the pull request. The
UX Agent then designs every screen again.
