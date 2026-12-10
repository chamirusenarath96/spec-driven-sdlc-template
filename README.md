# Spec-Driven, Agent-Run SDLC Template

A GitHub template repository for running a spec → build → review software
lifecycle where AI agents do the spec drafting, implementation and a first
review, coordinated through GitHub Issues, GitHub Projects (v2) and GitHub
Actions. Humans approve specs and merge code.

> Generated from `spec-driven-sdlc-template`. See
> [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for the design rationale.

## What this gives you

| Piece | Where |
|---|---|
| Spec-driven workflow (specify → clarify → plan → tasks → implement) | [Spec Kit](https://github.com/github/spec-kit) `/speckit.*` commands, installed via `specify init --here` — see [docs/SETUP.md](docs/SETUP.md) |
| Ticket/PM tool | **GitHub Issues + Projects (v2)** — see [docs/AGENTS.md](docs/AGENTS.md#raising-issues) |
| Research / Dev / Review agent personas | [`.claude/agents/`](.claude/agents/) |
| Agentic workflows (GitHub Agentic Workflows, `gh-aw`) | [`.github/workflows/agent-*.md`](.github/workflows/) |
| General-purpose PR review | [CodeRabbit](https://coderabbit.ai) via [`.coderabbit.yaml`](.coderabbit.yaml) — see [docs/CODE_REVIEW.md](docs/CODE_REVIEW.md) |
| CI, deploy, perf, digest and agent milestones → Slack | Plain Actions workflows sharing one [`slack-notify` action](.github/actions/slack-notify/action.yml) |
| Project board | [docs/PROJECT_SETUP.md](docs/PROJECT_SETUP.md) |
| Pipeline docs | [docs/AGENTS.md](docs/AGENTS.md), [docs/WORKFLOWS.md](docs/WORKFLOWS.md) |
| Every key, secret and variable | [`.env.example`](.env.example) |

## Setup: start small, add as you need it

"Use this template" copies the files, but **not** secrets, variables, labels,
environments or rulesets. Each level below works on its own.

### Level 1: CI only (no configuration)

CI, the digest and the script tests run as they are. Replace the `TODO` steps
in `ci.yml`, `deploy.yml` and `perf.yml` with your own commands.

### Level 2: Slack (one secret)

Create a [Slack incoming webhook](https://api.slack.com/messaging/webhooks):

```bash
gh secret set SLACK_WEBHOOK_URL
```

To @mention people, add these optional variables. Member IDs start with `U`,
user group IDs with `S`.

```bash
gh variable set SLACK_USER_MAP --body '{"your-github-login":"U0123ABC"}'
```

```bash
gh variable set SLACK_REVIEWERS --body "S0456DEF"
```

```bash
gh variable set SLACK_APPROVERS --body "U0123ABC"
```

For a live feed of PR activity, also run these in your Slack channel (GitHub's
Slack app):

```
/github signin
/github subscribe owner/repo pulls reviews comments
```

### Level 3: agents in preview mode

1. Run the **Setup labels** workflow once (Actions tab).
2. Install [Spec Kit](https://github.com/github/spec-kit) and commit what it
   adds. The agents stop without it.

   ```bash
   specify init --here --ai claude
   ```

3. Add two secrets: an Anthropic API key, and a fine-grained token with
   "Copilot Requests: Read" for the Review Agent.

   ```bash
   gh secret set ANTHROPIC_API_KEY
   ```

   ```bash
   gh secret set COPILOT_GITHUB_TOKEN
   ```

4. Create the `agent-approval` environment (Settings → Environments) and add
   yourself as a required reviewer.
5. Open a **Feature request** issue and read the preview in the run summary.

### Level 4: agents that write

Create a GitHub App, uncomment `github-app:` and remove `staged: true` in the
agent workflows, run `gh aw compile`, and commit the lock files. Add a ruleset
on `main` requiring your approval. Steps are in [docs/SETUP.md](docs/SETUP.md).

## Using it day to day

| You do | The system does |
|---|---|
| Open a Feature request issue | Research Agent drafts a spec or asks questions |
| Answer, then re-add `needs-spec` | Research Agent tries again |
| Merge the spec PR, add `spec-approved`, approve the run | Dev Agent opens a draft PR |
| Mark the PR ready for review | CodeRabbit (if installed) reviews it and reviewers are pinged |
| Approve and merge | Deploy runs and Slack is updated |

## The full picture: issue to merge

```mermaid
flowchart TB
    subgraph Human["Human"]
        H1["Raise issue (needs-spec)"]
        H2["Answer questions,<br/>re-add needs-spec"]
        H3["Merge spec PR,<br/>label spec-approved,<br/>approve environment"]
        H4["Approve and merge"]
    end
    subgraph RA["Research Agent"]
        R1["/speckit.specify + clarify/"]
        R2{"Open questions?"}
        R3["/speckit.plan + tasks/"]
        R4["Draft spec PR"]
    end
    subgraph DA["Dev Agent"]
        D1{"Blocked or<br/>spec not merged?"}
        D2["/speckit.analyze + implement/"]
        D3["Draft implementation PR"]
        D4["Comment and stop"]
    end
    subgraph RV["Review Agent"]
        V1["Comment review against<br/>acceptance criteria"]
    end

    H1 --> R1 --> R2
    R2 -->|yes| H2 --> R1
    R2 -->|no| R3 --> R4 --> H3 --> D1
    D1 -->|yes| D4
    D1 -->|no| D2 --> D3 --> V1 --> H4
```

GitHub Issues and Projects are the only ticket system. `/speckit.taskstoissues`
(one issue per task) is for local sessions; the CI agents do not use it. See
[docs/AGENTS.md](docs/AGENTS.md) for labels and states.

## Architecture

```mermaid
flowchart TB
    H["Humans:<br/>raise issues, label, approve, merge"]

    subgraph repo["GitHub repository"]
        IS["Issues + labels<br/>(Projects board)"]
        SRC["Personas, Spec Kit commands,<br/>specs/, code"]
        PR["Draft spec and feat PRs"]
    end

    subgraph agentic["Agentic workflows (agent-*.md compiled to *.lock.yml)"]
        direction TB
        GATE["Activation: role check, daily budget,<br/>agent-approval (Dev only)"]
        AG["Sandboxed agent job<br/>read-only token, network firewall"]
        TD["Threat detection"]
        SO["Safe-outputs job<br/>staged = preview only"]
        GATE --> AG --> TD --> SO
    end

    PROXY["API proxy<br/>holds model credentials"]
    MODELS["Claude: Research, Dev<br/>Copilot: Review"]

    subgraph plain["Plain GitHub Actions"]
        direction TB
        CI["ci, deploy, perf"]
        DG["project-digest, agent-notify"]
        CC["gh-aw-compile:<br/>lock files up to date?"]
    end

    SL["Slack"]
    CR["CodeRabbit"]

    H --> IS
    H -->|"approve and merge"| PR
    IS -->|"needs-spec / spec-approved"| GATE
    PR -->|"feat PR: Review Agent"| GATE
    SRC --> AG
    AG <--> PROXY <--> MODELS
    SO -->|"comments, labels"| IS
    SO -->|"draft PRs (via GitHub App),<br/>review comments"| PR
    PR --> CI
    PR --> CC
    PR --> CR
    CI --> SL
    PR --> DG
    DG --> SL
```

How a run works:

1. A label or pull request event starts a workflow. Activation checks who
   triggered it and the budget, and the Dev Agent also waits for approval.
2. The agent runs in a sandbox with a read-only token. Model credentials stay
   in the API proxy, not in the agent.
3. The agent can only *request* changes. Threat detection screens the requests,
   then a separate job applies them, or just previews them while staged.
4. CI, deploys, digests and Slack messages are plain Actions with no agent.

Safe outputs are further limited by file and label allowlists. The Review Agent
uses a different model from the one that wrote the code. See
[docs/WORKFLOWS.md](docs/WORKFLOWS.md).

## Slack notifications

All sources are plain Actions workflows, so no message depends on an agent
choosing to send it. People are @mentioned only when they need to act.

| When | Message | Mentions |
|---|---|---|
| PR opened or ready for review | PR title and link | `SLACK_REVIEWERS` (not for drafts) |
| Review requested | PR title and link | The requested reviewer |
| Changes requested | Review link | PR author |
| CI finishes | Result, tests, coverage | PR author, on failure |
| `spec-approved` added | Dev Agent waiting for approval | `SLACK_APPROVERS` |
| `needs-clarification` added | Research Agent has questions | Issue author |
| Deploy, weekly benchmark | Status and numbers | Nobody |
| Weekdays 17:00 UTC | Open PRs (age, CI, waiting on), feature task progress, CI and deploy state | Nobody |

A mention falls back to `SLACK_REVIEWERS` when the author is not in the user
map. Labels and PRs created by agents trigger these alerts only after the
GitHub App is set up (Level 4). PRs from forks send nothing, because they
cannot read secrets.

## Status

This is scaffolding: it ships no application code, credentials or Slack
channel. The test, deploy and benchmark steps are `TODO` placeholders. See
[docs/SETUP.md](docs/SETUP.md).
