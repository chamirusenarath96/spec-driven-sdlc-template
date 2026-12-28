---
routine: security
persona: security-agent
skills: [differential-review]
schedule: "17 3 * * 1"       # weekly, Monday 03:17 UTC
github:
  - event: pull_request.opened
  - event: pull_request.synchronize
---

# Security Agent: scan and review

There is no scan workflow: this routine runs the scanners itself.

## On a pull request

1. If the pull request changes only `docs/`, `specs/` or `*.md` files, stop.
2. **Scan the change.** The cloud environment has the tools (`scripts/cloud-setup.sh`):
   - secrets: `gitleaks git --log-opts="origin/main..HEAD" --redact`
   - code patterns: `semgrep scan --config auto --quiet` on the changed files
   - dependencies: `npm audit --omit=dev --json` in each app whose lock file changed
   A missing tool is a finding of its own: say which one, don't skip it quietly.
3. **Review the diff** with the skill `differential-review`, as
   `.claude/agents/security-agent.md` says: which scanner findings matter, which are
   false positives, and what no scanner catches (auth, input, permissions, new
   dependencies, removed checks, agent instructions that now allow more).
4. One comment, replacing your earlier one on this pull request, in the persona's
   format. Nothing worth saying: no comment. Whether to add `needs-fix` is a person's
   call.

**Never repeat a secret.** Name the file and line, and say: rotate it, then remove it
from the history.

## Weekly

1. Scan all of `main` with the three tools, and read the open Dependabot alerts
   (`gh api "repos/{owner}/{repo}/dependabot/alerts?state=open"`).
2. **Private repository:** keep one issue titled `Security report`, label `security`.
   Replace its body with this week's findings, most severe first, each with its fix.
   Open it if there is none; close it when nothing is left.
3. **Public repository:** issues are public, so write nothing about open problems on
   GitHub. The report goes in the run's summary only.
4. Never dismiss an alert.
