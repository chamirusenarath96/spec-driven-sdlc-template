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
`item_number`. There are no scheduled agent sweeps.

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
| `SLACK_WEBHOOK_URL` | `ci.yml`, `deploy.yml`, `perf.yml`, `project-digest.yml`, `agent-notify.yml` | Posts to your project's Slack channel — every caller checks it's set and skips the notification silently if not |
| `GITHUB_TOKEN` (default) | all workflows | Standard Actions token; `gh-aw` safe-outputs and `project-digest.yml`'s `gh` calls use this |

See [`.env.example`](../.env.example) for the same list with local-dev
notes, and [SETUP.md](SETUP.md) for how to actually set each one.
