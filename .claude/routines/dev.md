---
routine: dev
persona: dev-agent
skills: [speckit-analyze, speckit-implement, test-driven-development, verification-before-completion,
         react-best-practices, shadcn, impeccable, web-design-guidelines]
schedule: "7 8 * * *"        # daily, 08:07 UTC
github:
  - event: pull_request.closed
    filters: { is_merged: true, labels: "contains spec" }
  - event: pull_request.closed
    filters: { is_merged: true, labels: "contains ux" }
---

# Dev Agent: build an approved spec

## Find the work

- **Started by a merged spec PR:** read its `Item: #N`. If the spec needs a design
  (`bash scripts/ux-needed.sh` prints `true`), stop: the UX routine goes first.
  Otherwise move the item to `Ready to build`.
- **Started by a merged ux PR:** move its item from `Designing` to `Ready to build`.
- Then, and on the daily run: `python3 scripts/board.py pick "Ready to build"`. It
  respects `Needs first` and takes one build per stream. Nothing: stop. If an event
  started you and the picked item is another one, build the picked one: it comes first.

## Do the work

Move the item to `Building`. Follow `.claude/agents/dev-agent.md`: `/speckit.analyze`,
then `/speckit.implement`, test first, on a branch `claude/<issue>-<slug>`.

Run the checks yourself before you open the pull request; nothing else runs them:
`bash scripts/app-checks.sh run <app>`, and `browser` if the app has browser tests.
A **bug** needs a test that fails without the fix: show it in the pull request.

Open a **draft** pull request titled `feat: <title>` (or `fix:` for a bug), label
`agent-generated`, body `Closes #N` with each acceptance criterion and the check
results. Move the item to `In review`. The Review and Security routines start on it.

Blocked, or the spec has a gap? Comment on the issue, set `Waiting`, and leave the
item in `Building`.
