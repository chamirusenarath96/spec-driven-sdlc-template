---
routine: ux
persona: ux-agent
skills: [impeccable, shadcn, frontend-design, web-design-guidelines]
schedule: "7 7 * * *"        # daily, 07:07 UTC
github:
  - event: pull_request.closed
    filters: { is_merged: true, labels: "contains spec" }
---

# UX Agent: design the screens of an approved spec

## Find the work

- **Started by a merged spec PR:** read its `Item: #N`. Run
  `bash scripts/ux-needed.sh < specs/NNN-slug/spec.md`. If it
  prints `false`, stop: the Dev routine builds it. If `true`, move the item to
  `Designing`.
- **Daily:** `python3 scripts/board.py pick "Designing"`, skipping items that already
  have an open `ux:` pull request. Nothing: stop.
- An issue labelled `design-system` with no `DESIGN.md` yet: write the design
  guideline instead, as the persona says.

## Do the work

Follow `.claude/agents/ux-agent.md`: `specs/NNN-slug/ux.md` and HTML mockups. If a
design was chosen before the spec (`docs/design/<issue>-*/`), build on it.

Open a pull request, ready for review, titled `ux: <title>`, label `ux`, body
starting with `Item: #N`. Leave the item in `Designing`. A person reviews and merges
it; that starts the Dev routine.
