# Workflows

## Agentic workflows (`gh-aw`)

`.github/workflows/agent-research.md`, `agent-dev.md`, `agent-review.md` are
written in [GitHub Agentic Workflows](https://github.github.com/gh-aw/)
Markdown format — natural-language instructions with YAML frontmatter for
triggers/permissions/safe-outputs. They are **not** runnable as-is; compile
them first:

```bash
gh extension install github/gh-aw --pin v1.4.8
```

```bash
gh aw compile
```

Commit both the `.md` and the generated `.lock.yml`. `gh-aw-compile.yml` fails
a PR whose lock files are stale.

### Triggers and limits

| Workflow | Trigger | Who | Engine | AI credits run / day |
|---|---|---|---|---|
| `agent-research.md` | `needs-spec` label on an issue | admin, maintainer, write | Claude | 200 / 1000 |
| `agent-dev.md` | `spec-approved` label + `agent-approval` environment | admin, maintainer | Claude | 800 / 2000 |
| `agent-review.md` | `feat:` / `agent-generated` PR opened or updated | admin, maintainer, write | Copilot | 150 / 1000 |

Command labels are removed when the run starts; add the label again to re-run.
The Research and Dev workflows can also be dispatched manually with
`item_number`. With the Notion roadmap, `notion-roadmap.yml` dispatches them once
a day for items marked Ready for spec or Spec approved.

### Safe outputs

| Workflow | May request | Limits |
|---|---|---|
| Research | draft PR, 1 comment, label | `specs/**` only |
| Dev | draft PR, 1 comment, label | `src/**`, `tests/**`, `specs/**` (adjust to your layout) |
| Review | up to 10 inline comments, 1 review | `COMMENT` only |

All start with `staged: true` (preview only). Never add write permissions to
the top-level `permissions:` block, and never use `pull_request_target`.

Not implemented here: separate plan/slice stages with sub-issues, and
production-incident triage.

### Spec Kit dependency

`agent-research.md` and `agent-dev.md` invoke real
[Spec Kit](https://github.com/github/spec-kit) slash commands
(`/speckit.specify`, `/speckit.plan`, `/speckit.implement`, etc. — see
`.claude/agents/research-agent.md` and `dev-agent.md`). The runner does
**not** need the `specify` CLI installed at workflow-run time: `specify init
--here` (a one-time local step, see [SETUP.md](SETUP.md)) writes the actual
command files into `.claude/commands/speckit.*.md`, and those get committed
to the repo like any other file. Claude Code reads them the same way in a
GitHub Actions runner as it would in your terminal. If those command files
are missing (Spec Kit was never installed), the agents will fail to find
`.claude/commands/speckit.*.md` and stop rather than improvise the spec
structure by hand — that's deliberate, not a bug to work around by re-adding
freeform templates.

### Budget controls

`max-ai-credits`, `max-daily-ai-credits` and `timeout-minutes` are set in each
workflow. Raise them only after checking real usage with `gh aw logs`.

### What it costs

Each agent run is billed in AI credits (1 credit = $0.01, by Anthropic for
Claude, by GitHub for Copilot), capped per run and per day by the numbers in
the table above. A clarification round ends the run, and waiting costs no AI.
Every restart, whether from Slack or by re-adding `needs-spec`, is a new run
that starts from scratch and counts against the daily cap. The agent keeps its
draft spec in the questions comment so the next run can continue from it. See
the README, [What it costs](../README.md#what-it-costs).

## Spec Slack channels (plain GitHub Actions)

| Workflow | Trigger | Does | Permissions |
|---|---|---|---|
| `spec-slack.yml` | `needs-clarification` added; `needs-spec` added again; issue closed; manual with `issue` | Creates or reuses `#<prefix>-spec-<issue>-<slug>`, posts one message per question, switches the sync on; stops waiting if answered on GitHub; archives on close | `issues: write`, `actions: write` |
| `spec-slack-sync.yml` | Every 10 minutes while switched on; manual | When someone in `SLACK_USER_MAP` says `done` or reacts ✅, copies the answers to the issue, removes `needs-clarification` and dispatches the Research Agent; switches itself off when nothing is waiting | `issues: write`, `actions: write` |

Both call `.github/scripts/spec-slack.sh`; its pure parts are tested by
`test-spec-slack.sh` and the whole round trip by `test-spec-slack-flow.sh`
(fake Slack and `gh`). State lives in one hidden comment per issue. The
Research Agent is restarted with `workflow_dispatch`, and gh-aw checks the
repository role of the person who said done (`aw_context.actor`), not the
bot's. Failures file one `slack` issue (P2), however often the job fails.

## Notion roadmap (plain GitHub Actions)

| Workflow | Trigger | Does | Permissions |
|---|---|---|---|
| `notion-roadmap.yml` | Two daily runs; PR opened, edited, closed; `needs-spec`, `spec-approved`, `needs-clarification`, `blocked` labels; manual with `task` | Corrects PR links and statuses in Notion. The daily runs then start the Research or Dev Agent for the next item of each stream | `issues: write`, `actions: write` |

It calls `.github/scripts/notion-roadmap.sh`, tested by
`test-notion-roadmap.sh` (fake Notion and `gh`). It always checks out the
default branch, so a PR cannot change the script that receives the token, and
ignores fork PRs. Agents are started with `workflow_dispatch`, and gh-aw checks
the repository role of `NOTION_ACTOR`. Failures file one `notion` issue (P2).
Rules and setup: [NOTION_SETUP.md](NOTION_SETUP.md).

## CI / Deploy / Perf / Digest / Agent-Notify (plain GitHub Actions)

`ci.yml`, `deploy.yml`, `perf.yml`, `project-digest.yml`, and
`agent-notify.yml` are ordinary GitHub Actions — no agent involvement, no
compile step. Fill in the `TODO` steps in `ci.yml`/`deploy.yml`/`perf.yml`
for your actual stack; `project-digest.yml` and `agent-notify.yml` need no
stack-specific changes.

## Slack notifications

Every message goes through
[`.github/actions/slack-notify`](../.github/actions/slack-notify/action.yml).
The list of events and who gets mentioned is in the
[README](../README.md#slack-notifications).

- `title`, `summary` and `fields` are escaped, so PR titles and commit messages
  cannot ping a channel or disguise a link.
- `details` is **not** escaped. Only pass text your own script has escaped, as
  `.github/scripts/digest.sh` does.
- `mention` takes GitHub logins, mapped to Slack IDs by `SLACK_USER_MAP`.
- It posts with `bot-token` + `channel` when both are set, otherwise with
  `webhook-url`, otherwise skips with a notice. `agent-notify.yml` picks the
  channel with `spec-slack.sh route`: the spec's channel for issues and PRs
  linked to one ("Spec for #N", "Closes #N"), `SLACK_HOME_CHANNEL` otherwise.

### Why agent milestones aren't emitted by the agent

A message sent by an agent depends on its run reaching that step and reporting
accurately. `agent-notify.yml` reads real GitHub events instead, so it works the
same for humans and agents.

## Required secrets

| Secret | Used by | Purpose |
|---|---|---|
| `ANTHROPIC_API_KEY` | Research, Dev | Claude engine and threat detection (not needed with WIF) |
| `COPILOT_GITHUB_TOKEN` | Review | Copilot engine |
| `AGENT_APP_PRIVATE_KEY` (+ variable `AGENT_APP_CLIENT_ID`) | Research, Dev | Opens PRs that trigger CI, once not staged |
| `SLACK_BOT_TOKEN` (+ variables `SLACK_HOME_CHANNEL`, `SLACK_APP_PREFIX`, `SLACK_USER_MAP`) | every Slack caller, `spec-slack.yml`, `spec-slack-sync.yml` | Posts to the home channel and runs the channel per spec. Preferred over the webhook when both are set |
| `SLACK_WEBHOOK_URL` | `ci.yml`, `deploy.yml`, `perf.yml`, `project-digest.yml`, `agent-notify.yml` | Posts to one Slack channel when there is no bot token. With neither, notifications are skipped with a notice |
| `NOTION_TOKEN` (+ variables `NOTION_DATA_SOURCE_ID`, optional `NOTION_ACTOR`, `NOTION_PROJECT_ID`) | `notion-roadmap.yml` | Reads and updates the roadmap. Without it the workflow does nothing |
| `GITHUB_TOKEN` (default) | all workflows | Standard Actions token; `gh-aw` safe-outputs and `project-digest.yml`'s `gh` calls use this |

See [`.env.example`](../.env.example) for the same list with local-dev
notes, and [SETUP.md](SETUP.md) for how to actually set each one.
