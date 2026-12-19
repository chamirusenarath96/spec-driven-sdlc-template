---
# Dev Agent. After editing: `gh aw compile`, commit this file AND
# agent-dev.lock.yml. Never edit the lock file by hand.
on:
  label_command:
    name: spec-approved   # add only after the spec PR is merged
    events: [issues]
  # Only admins and maintainers can start it. Merging the PR it opens stays
  # manual (protect main, docs/SETUP.md). To require approval before every
  # run as well, add `manual-approval: agent-approval` (an environment with
  # required reviewers) and recompile.
  roles: [admin, maintainer]

permissions:
  contents: read
  issues: read
  pull-requests: read

# Copilot engine, same token and billing as agent-research.md.
engine:
  id: copilot
  model: sonnet

tools:
  edit:
  # mkdir: the edit tool cannot create parent directories, so without it the
  # agent cannot add files under a folder that does not exist yet.
  # Copilot CLI matches entries by command name ("mkdir:*", "npm test:*"),
  # so an entry with flags such as "mkdir -p:*" never matches.
  bash: ["git status", "git diff:*", "git log:*", "ls:*", "cat:*", "grep:*", "mkdir:*", "npm ci", "npm test:*", "npm run:*"]

network:
  allowed: [defaults, node]   # swap `node` for your stack's ecosystem

# AI credits (1 credit = $0.01). Copilot Pro includes 1,500 a month, so these
# caps are sized to fit it. Raise them after checking real usage (gh aw logs).
max-ai-credits: 500
max-daily-ai-credits: 800
timeout-minutes: 45

safe-outputs:
  staged: true            # preview only. Remove once the previews look right.
  threat-detection: true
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

Spec Kit steps such as `/speckit.implement` are prompt files, not shell
commands. For each one, open `.claude/skills/speckit-<name>/SKILL.md` (Spec Kit 1.x) or
`.claude/commands/speckit.<name>.md` (older Spec Kit), whichever exists, and follow its instructions, using the
text after the command name as its argument.

Target issue: #${{ github.event.issue.number || github.event.inputs.item_number }}.

1. **Blockers first.** If the issue is blocked by another issue that is still
   open, comment which one, add the label `blocked`, and stop.
2. Find the merged `specs/NNN-slug/` directory for this issue. If it is not on
   the default branch, comment that the spec PR must be merged first and stop.
3. **Front end.** If `spec.md` says "UI/UX design: required" (or the issue
   has the label `ux-required`), `specs/NNN-slug/ux.md` must also be on the
   default branch. If it is not, comment that the UX design must be merged
   first (add `needs-ux` to start the UX Agent), add the label `blocked`, and
   stop. If it is, build every UI change exactly as `ux.md` and its mockups
   show: layout, states, copy, accessibility. Do not invent design. For any UI
   work, read `.claude/skills/DESIGN_SKILLS.md`: use `frontend-design` only
   where `ux.md` leaves something open, and check your UI code against
   `web-design-guidelines/references/command.md` before opening the PR.
4. Run `/speckit.analyze`. Stop and comment if it finds a real gap.
5. Run `/speckit.implement`, then the tests and linter. Create any missing
   directory with `mkdir -p <dir>` before writing files into it.
6. Open one pull request with `Closes #<issue>` and a link to the spec, and add
   the label `in-review`. If tests could not run, say so in the description.

You cannot write to GitHub directly; use safe outputs.
