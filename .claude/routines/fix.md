---
routine: fix
persona: fix-agent
skills: [receiving-code-review, systematic-debugging, verification-before-completion, shadcn, impeccable]
schedule: "7 11 * * *"       # daily, 11:07 UTC, for labels the events missed
github:
  - event: pull_request.labeled
    filters: { labels: "contains needs-fix" }
---

# Fix Agent: address review comments and failed checks

Routines can't start on a comment, so the signal is a label: a person, or the Review
routine after failed checks, adds `needs-fix` to a pull request.

## Find the work

- **Started by the label:** that pull request.
- **Daily:** open pull requests with `needs-fix`. Take the oldest. None: stop.

## Do the work

Follow `.claude/agents/fix-agent.md`:

- The open review comments, the Security routine's comment, and failed checks. Check
  each comment before you act on it (`receiving-code-review`); the spec wins over a
  comment.
- A comment that starts with `/ui <command>` (`polish`, `audit`, `critique` and the
  others in `.claude/skills/DESIGN_SKILLS.md`) runs that `impeccable` command on the
  pull request's UI files.
- A failed check: find the root cause first (`systematic-debugging`). Never weaken or
  delete a test to make it pass.

Run the checks, push **one commit** to the pull request's branch, reply to each
comment with what you did, and remove the label `needs-fix`.
