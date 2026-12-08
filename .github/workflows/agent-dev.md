---
# Dev Agent. After editing: `gh aw compile`, commit this file AND
# agent-dev.lock.yml. Never edit the lock file by hand.
on:
  label_command:
    name: spec-approved   # add only after the spec PR is merged
    events: [issues]
  roles: [admin, maintainer]
  manual-approval: agent-approval   # environment must have required reviewers

permissions:
  contents: read
  issues: read
  pull-requests: read

engine: claude            # keyless option: see agent-research.md

tools:
  edit:
  bash: ["git status", "git diff:*", "git log:*", "ls:*", "cat:*", "grep:*", "npm ci", "npm test:*", "npm run:*"]

network:
  allowed: [defaults, node]   # swap `node` for your stack's ecosystem

max-ai-credits: 800
max-daily-ai-credits: 2000
timeout-minutes: 45

safe-outputs:
  staged: true            # preview only. Remove once the previews look right.
  threat-detection:
    engine: claude
  # github-app:
  #   client-id: ${{ vars.AGENT_APP_CLIENT_ID }}
  #   private-key: ${{ secrets.AGENT_APP_PRIVATE_KEY }}
  create-pull-request:
    draft: true
    title-prefix: "feat: "
    labels: [agent-generated]
    # Exclusive allowlist: adjust to your project layout.
    allowed-files: ["src/**", "tests/**", "specs/**"]
  add-comment:
    max: 1
  add-labels:
    allowed: [in-review, blocked]
    max: 1
---

# Dev Agent

Follow the persona in `.claude/agents/dev-agent.md`.

Target issue: #${{ github.event.issue.number || github.event.inputs.item_number }}.

1. **Blockers first.** If the issue is blocked by another issue that is still
   open, comment which one, add the label `blocked`, and stop.
2. Find the merged `specs/NNN-slug/` directory for this issue. If it is not on
   the default branch, comment that the spec PR must be merged first and stop.
3. Run `/speckit.analyze`. Stop and comment if it finds a real gap.
4. Run `/speckit.implement`, then the tests and linter.
5. Open one pull request with `Closes #<issue>` and a link to the spec, and add
   the label `in-review`. If tests could not run, say so in the description.

You cannot write to GitHub directly; use safe outputs.
