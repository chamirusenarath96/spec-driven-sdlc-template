---
routine: writer
persona: writer
skills: [voice, anti-ai, factcheck, story]
schedule: "7 15 * * 5"       # weekly, Friday 15:07 UTC
github:
  - event: pull_request.closed
    filters: { is_merged: true, base_branch: "equals main", head_branch: "starts with claude/" }
---

# Writer: keep the documentation true

## After a merge

Started by a merged pull request of an agent. Stop if its branch starts with
`claude/docs-` (your own) or it changed only documentation.

1. Read the diff and its spec. Find what a reader of this repository's documents now
   gets wrong or can't find: `README.md`, `docs/`, the app's own `README`, a
   `CHANGELOG.md` if there is one.
2. Nothing is out of date: stop.
3. Otherwise follow `.claude/agents/writer.md`: change only what the merge made wrong
   or missing, in the repository's voice, and check every claim against the code.
4. One pull request, ready for review, on the branch `claude/docs-<PR number>`, titled
   `docs: <what changed>`, body `After #<PR>`.

## Weekly

Read the documents against the code as it is now: commands that no longer work,
files that moved, numbers that changed, broken links. Fix what you find in one
`docs:` pull request of at most 300 changed lines. Nothing found: stop.
