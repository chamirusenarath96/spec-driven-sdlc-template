# Implementation Plan: Fix failing checks automatically, with a limit

**Issue**: #21 | **Date**: 2026-12-26 | **Spec**: [spec.md](spec.md)

## Summary

A plain workflow, `auto-fix.yml`, wakes up when CI or the Fix Agent ends. One
script, `auto-fix.sh`, decides: start the Fix Agent, ask a person, or do nothing.
The Fix Agent gets a second way to start, next to `/fix`.

## Technical Context

- **Language**: bash + jq + `gh`, built like `costs.sh`: decisions without network access that are tested, and a thin part that calls GitHub
- **State**: one comment on the pull request, written by the workflow's account, with the number of attempts. Look-alikes are ignored, as in `costs.sh`
- **Triggers**: `workflow_run` (completed) for `CI` and `Fix Agent`

## Research

- Compiled in a throwaway copy with gh-aw 1.4.8: `slash_command` and `workflow_dispatch` work together in one agent. The input must be optional, and the targets of the push and the comment must name the pull request, because a dispatched run has no triggering one.
- gh-aw checks the role of `aw_context.actor` for a dispatched run. `roadmap.sh` starts the Dev Agent this way already.
- The failed step comes from the annotation `lint failed`, `typecheck failed`, `test failed`, `build failed` or `install failed` that `app-checks.sh` writes.
- `workflow_run` always uses the script from `main`, so a pull request can't change it.

## Decisions

| Decision | Why | Not chosen |
|---|---|---|
| Off until a person sets the number | The rules say only a person accepts a new cost | On by default |
| The Fix Agent, with a second trigger | Same rules, limits and allowed files | A seventh agent: more to maintain |
| Stop when an attempt pushes nothing | A second try with the same input rarely helps and costs the same | Always use all attempts |
| Guard as a script and a commit status | Does not depend on what the agent says, and is visible next to the checks | Asking the Review Agent: costs credits |
| No check of `main` when it has no result yet | One missing result should not block a repair | Waiting for it |

## Order of the decision

1. Off, not an agent's pull request, or not its newest commit → do nothing.
2. Check passed → if there were attempts, note the result. Done.
3. Last commit is an automatic fix and the guard is red → ask a person.
4. Install failed, cancelled, timed out, or `main` fails too → ask a person.
5. Attempts used up, or the last one pushed nothing → ask a person.
6. Otherwise count the attempt, then start the Fix Agent.

A person is asked once per pull request, not at every later failure.

## Constitution Check

| Principle | Result |
|---|---|
| I. Spec before code | Pass |
| II. People decide | Pass: opt-in cost, a limit, and a person still approves and merges |
| III. Tests prove it | Pass: decisions, guard and starts are tested with a fake `gh`. Manual check: one live repair, in the later demo project, because it costs credits |
| IV. Safe and private | Pass: the log is cut to its last 200 lines and given as data; the check that makes it has no secrets. Rights: `actions`, `issues`, `pull-requests` and `statuses` write, `contents` and `checks` read |
| V. Simple and in scope | Pass: no new service. Cost: none while off, else at most the table in the spec |

## Files

```text
.github/scripts/auto-fix.sh             decide, guard, start, ask
.github/scripts/test-auto-fix.sh        the tests
.github/scripts/roadmap.sh              gives the person who approved an item
.github/workflows/auto-fix.yml
.github/workflows/agent-fix.md          second trigger, failure log (and its compiled file)
.claude/agents/fix-agent.md             rules for repairing a check
.github/workflows/scripts-test.yml      runs the new test
README.md, docs/WORKFLOWS.md, docs/AGENTS.md, docs/LABELS.md, docs/COSTS.md, .env.example
```

## Undo

Set `AUTO_FIX_ATTEMPTS` to 0. Nothing else changes.
