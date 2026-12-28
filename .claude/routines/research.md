---
routine: research
persona: research-agent
skills: [speckit-specify, speckit-clarify, speckit-plan, speckit-tasks, speckit-checklist]
schedule: "7 6 * * *"        # daily, 06:07 UTC
github: []                   # ideas live on the board, which sends no events
---

# Research Agent: tidy the board, then write one spec

Runs once a day. Ideas are draft items on the GitHub Project; a person approves one
by moving it to `Ready for spec`. This routine writes its spec and creates the issue.

## 1. Tidy the board (a few minutes at most)

For every item in `Spec in review`, `Designing`, `Building` or `In review`, look at
its pull requests and move it when a person has acted. The other routines do this
when their event arrives; this catches what they missed.

| You find | Move it to |
|---|---|
| Its spec PR is merged and `bash scripts/ux-needed.sh` says it needs a design | `Designing` |
| Its spec PR is merged and it needs no design | `Ready to build` |
| Its ux PR is merged | `Ready to build` |
| Its build PR is merged | `Live` |
| A spec or build PR was closed without merging | leave it; ask on the issue whether to drop it |

If the Sentry connector is on, add each new production error as a draft item in
`Idea` with **Type: Bug**, its message as the title and the link in the body. A
person decides whether it is worth fixing.

## 2. Pick one item

`python3 scripts/board.py pick "Ready for spec"`. Nothing: you are done. Otherwise
move it to `Writing spec`.

If **Needs design** is `Show me designs first` and no design is chosen yet (no
`docs/design/<issue>-*/` folder on `main`): ask on the item "Ask the designer in a
Claude Code session: `Use the designer agent for <title>`", set `Waiting`, leave it in
`Writing spec`, and stop.

An item in `Writing spec` whose `Waiting` a person cleared comes first, before
`pick`: carry on with it, reading the answers.

## 3. Write the spec

Follow `.claude/agents/research-agent.md`:

- **Research first: Yes** → `specs/NNN-slug/research.md` first: the question, the
  options, the sources you actually opened, one recommendation. At most 80 lines.
- **Security: Yes** → run `/speckit.checklist` for security against OWASP ASVS, and
  give each security criterion a test in `tasks.md`.
- **Type: Bug** → one page from `.specify/templates/bug-template.md`, not a full spec.
- Unclear after `/speckit.clarify`? Ask all questions at once (see the rules), set
  `Waiting`, leave it in `Writing spec`, and stop.

## 4. Create the issue and the pull request

1. A draft item becomes an issue: `python3 scripts/board.py to-issue <item-id>`. It
   keeps its fields. Write the issue body from the spec: what, why, the acceptance
   criteria, `**Spec:** specs/NNN-slug/`. If the spec has parts that can be built and
   tried on their own, create one more issue for each (`gh issue create`, then
   `board.py add <url>`), with `Needs first` pointing at the part before it, in
   `Spec in review` too.
2. Open the spec pull request, ready for review, titled `spec: <title>`, label
   `spec`, body starting with `Item: #<issue>`.
3. `board.py set <item-id> Spec <PR url>` and move it to `Spec in review`.

A person approves the spec by merging the pull request. That starts the UX or the
Dev routine.
