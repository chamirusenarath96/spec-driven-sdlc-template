# Project rules

A template for a spec-driven workflow run by agents: an issue becomes a spec, an
approved spec becomes code, and people approve and merge.

## Roadmap

- One GitHub issue is one roadmap item. Its labels are its status, and the only
  status that counts. Details: [docs/ROADMAP.md](docs/ROADMAP.md).
- **Only a person sets `ready-for-spec` and `spec-approved`, and only a person
  approves merges.** Never add these labels, approve or merge on your own.
- A spec is approved once: its PR is merged, or a maintainer adds
  `spec-approved`. Don't ask for a second approval.
- Before opening an issue, look for one that already covers it and update that.
- `Needs first`, `Order` and `Question for you` are lines in the issue text. When
  you need an answer, write it in `Question for you` and add `waiting-for-you`.
- Close an issue only when it is `live` or `dropped`.
- If this repo is public, its issues are too: no personal data, budgets,
  secrets or open security problems.
- A GitHub Projects board is only a view. Don't rely on it.
- Notion is for documentation only: decisions, metrics, setup steps, research.

## Agents in a chat

The agents in `.claude/agents/` also work in a Claude Code session. When a person
asks for one of these, hand it to that agent by name instead of doing it yourself:

| The person asks | Agent |
|---|---|
| Designs for an issue, a design changed, "Use B", or an issue has `needs-design` | `designer` |
| "Review this page", or a look for a project without `DESIGN.md` | `designer` |
| A security look at a PR or a branch | `security-agent` |
| A big idea split into issues | `/split-idea` |

The Research, UX, Dev, Review, Fix, UI and Security Agents run in GitHub
Actions, started by labels and comments: [docs/AGENTS.md](docs/AGENTS.md). Don't
start them from a chat by adding a label a person must set. An issue with
`for-a-person` is not for any agent.

## Working here

- Specs live in `specs/NNN-slug/` and change through a pull request.
- Designs chosen before a spec live in `docs/design/<issue>-<slug>/`: see
  [docs/design/README.md](docs/design/README.md).
- A big idea is split with `/split-idea` into a plan in `docs/plans/`. A person merges
  it, and a workflow creates the issues: see [docs/plans/README.md](docs/plans/README.md).
- An issue with the label `bug` gets one page, from
  `.specify/templates/bug-template.md`, and a fix with a test that fails without it.
- The project rules are in
  [.specify/memory/constitution.md](.specify/memory/constitution.md). They win over
  every other document. Change them only through a pull request.
- Before you build or review, read [docs/LESSONS.md](docs/LESSONS.md): corrections from
  earlier reviews. `.specify/memory/constitution.md` wins over it. Never add to it while
  you build, review or fix: a person runs `/lessons` for that.
- After editing `.github/workflows/agent-*.md` or a persona in
  `.claude/agents/`, run `gh aw compile` and commit the `.lock.yml` files. Never
  edit a lock file by hand.
- Scripts in `.github/scripts/` have tests next to them. Run
  `bash .github/scripts/test-roadmap.sh`, `test-spec-slack.sh`,
  `test-spec-slack-flow.sh`, `test-slack-payload.sh`, `test-dependabot.sh`,
  `test-app-checks.sh`, `test-costs.sh`, `test-pr-pictures.sh`,
  `test-auto-fix.sh`, `test-ux-needed.sh`, `test-bug-path.sh`, `test-issue-fields.sh`,
  `test-production-errors.sh` and `test-lessons.sh`, and
  `python3 .github/scripts/test-plan-issues.py`, after changing them.
- `starters/nextjs` is what CI tests here. After changing it, run
  `bash .github/scripts/app-checks.sh run starters/nextjs`.
- A new workflow files an issue when it fails: follow
  `.claude/skills/gha-ci-failure-triage/SKILL.md`.
- The label list is in `.github/workflows/setup-labels.yml`. Change it together
  with [docs/LABELS.md](docs/LABELS.md).
- Diagrams are built from the `.excalidraw` files: see
  [docs/images/README.md](docs/images/README.md).
