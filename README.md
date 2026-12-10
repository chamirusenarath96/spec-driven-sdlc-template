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
| Every key and secret | [`.env.example`](.env.example) |

## Quickstart

1. Click **Use this template** on GitHub (or `gh repo create my-project --template <owner>/spec-driven-sdlc-template`).
2. Follow [docs/SETUP.md](docs/SETUP.md): install `gh-aw` and Spec Kit, write
   your constitution, add the secrets, the `agent-approval` environment and the
   GitHub Project.
3. **Raise a feature:** open a **Feature request** issue. Its `needs-spec`
   label starts the Research Agent, which drafts `specs/NNN-slug/` or asks you
   questions first.
4. Merge the spec PR, then label the issue `spec-approved`. After a reviewer
   approves the `agent-approval` environment, the Dev Agent implements it.
5. The Review Agent comments on the PR. **You** approve and merge.

Agents start in **staged mode**: they preview what they would do and write
nothing until you remove `staged: true`.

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
choosing to send it:

| Source | Fires on | Carries |
|---|---|---|
| **CI** (`ci.yml`) | Push to `main`, every PR | Pass/fail, test counts, coverage, duration |
| **Deploy** (`deploy.yml`) | Push to `main` | Environment, commit, URL |
| **Performance** (`perf.yml`) | Weekly / app-code push / manual | Latency, throughput, bundle size |
| **Project digest** (`project-digest.yml`) | Weekdays 17:00 UTC | Issue and PR counts by stage |
| **Agent milestones** (`agent-notify.yml`) | A `spec:` or `feat:` PR opens; a `feat:` PR is reviewed | PR link, author, reviewer, review state |

Leave `SLACK_WEBHOOK_URL` unset and notifications are skipped. CodeRabbit can
also post to Slack through its own dashboard integration.

## Status

This is scaffolding: it ships no application code, credentials or Slack
channel. The test, deploy and benchmark steps are `TODO` placeholders. See
[docs/SETUP.md](docs/SETUP.md).
