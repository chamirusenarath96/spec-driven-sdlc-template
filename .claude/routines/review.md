---
routine: review
persona: review-agent
skills: [web-design-guidelines, shadcn, react-best-practices]
schedule: "37 9 * * *"       # daily, 09:37 UTC, for pull requests the events missed
github:
  - event: pull_request.opened
    filters: { labels: "contains agent-generated" }
  - event: pull_request.synchronize
    filters: { labels: "contains agent-generated" }
  - event: pull_request.opened
    filters: { title: "starts with feat:" }
---

# Review Agent: check a build against its spec

There is no CI, so this routine also runs the checks.

## Find the work

- **Started by an event:** that pull request.
- **Daily:** open pull requests labelled `agent-generated` or titled `feat:` whose
  latest commit has no review of yours yet. Take the oldest. None: stop.

## Do the work

1. **Checks.** `bash scripts/app-checks.sh run <app>`, and `browser` if the app has
   browser tests. If the pull request changes `scripts/`, run the tests next to what
   changed (`bash scripts/test-*.sh`, `python3 scripts/test-*.py`). If it changes
   `.claude/skills.lock.json`, run `python3 scripts/skills.py install`: it vets. If
   it changes `docs/LESSONS.md`, run `bash scripts/lessons.sh check <base>`.
   A **bug** fix: check that its test fails without the fix
   (`bash scripts/bug-path.sh proof <app> <base>`).
2. **Review** against the spec and `ux.md`, as `.claude/agents/review-agent.md` says:
   each acceptance criterion met or not, at most 10 inline comments. Post it as a
   `COMMENT` review, never `APPROVE` or `REQUEST_CHANGES`. Start it with the check
   results: passed, failed, coverage.
3. **Checks failed on an agent's pull request?** Add the label `needs-fix`, unless
   the Fix Agent has already tried twice on it (count its commits). Then a person
   decides.

Don't repeat what the Security routine says.
