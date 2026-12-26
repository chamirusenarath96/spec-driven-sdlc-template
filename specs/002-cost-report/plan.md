# Implementation Plan: Cost and progress report per item and month

**Issue**: #19 | **Date**: 2026-12-26 | **Spec**: [spec.md](spec.md)

## Summary

One plain workflow, `cost-report.yml`, runs when an agent run ends, on the 1st of
each month, and by hand. One script, `costs.sh`, reads the credits from the run's
last job and writes the comment or the monthly report.

## Technical Context

- **Language**: bash + jq + `gh`, built like `roadmap.sh`: commands without network access that are tested, and a thin part that calls GitHub
- **Storage**: none. Each report is worked out again from the runs, so a missed run repairs itself
- **Triggers**: `workflow_run` (completed) for the six agents, `schedule`, `workflow_dispatch` with a month

## Research

Checked on real logs of the run of 2026-12-26 and in all six compiled workflows:

- The `conclusion` job has the step settings `GH_AW_AIC` (agent) and `GH_AW_THREAT_DETECTION_AIC` (safety scan), here 38.96113 and 23.16962. The workflow fills them in from job results.
- The `agent` job's log also has `AI Credits:` lines, but the agent's own text is in that log, so it is not used.
- The issue number is in the `activation` job's `aw_context` for runs started by `roadmap.yml`.
- `/fix` and `/ui` start from a comment, and the finished-run event does not say on which pull request. Such runs may be "not linked", but are still in the total.

Read only lines made of a timestamp, the exact name and a number, and only from
the `conclusion` job. If a name appears with two different numbers, the cost is
"unknown".

## Decisions

| Decision | Why | Not chosen |
|---|---|---|
| Read the logs through the API | No extra tool, no new permission beyond `actions: read` | `gh aw logs`: installs an extension on every run |
| One report issue | Simple to find, no new label | One issue per month: clutter |
| Runs one at a time (`concurrency`) | Two runs ending together must not write two comments | Locking in the script |

## Constitution Check

| Principle | Result |
|---|---|
| I. Spec before code | Pass |
| II. People decide | Pass: reports only |
| III. Tests prove it | Pass: saved, shortened logs and made-up months. Posting is tested with a fake `gh`, as in `test-spec-slack-flow.sh` |
| IV. Safe and private | Pass: spending is opt-in on public repos. Test logs contain no names, addresses or tokens. Rights: `contents`, `actions` and `pull-requests` read, `issues` write |
| V. Simple and in scope | Pass: no dependency, no service, $0 a month |

## Files

```text
.github/scripts/costs.sh              parse, comment, month, post
.github/scripts/test-costs.sh         the tests
.github/scripts/fixtures/costs/       shortened logs
.github/workflows/cost-report.yml
.github/workflows/scripts-test.yml    runs the new test
docs/COSTS.md, docs/WORKFLOWS.md, README.md (the COST_REPORT variable)
```

## Undo

Set `COST_REPORT` to `off`, or delete the workflow. Old comments stay.
