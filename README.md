# Spec-Driven, Agent-Run SDLC Template

A GitHub template repository for running a spec → build → review software
lifecycle where AI agents do the spec drafting, implementation and a first
review, coordinated through GitHub Issues, labels and GitHub Actions.
Humans approve specs and merge code.

> Generated from `spec-driven-sdlc-template`. See
> [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for the design rationale.

## How it works

```mermaid
flowchart LR
    IDEA(["Idea<br/>Feature request"])
    GO{{"You: ready-for-spec"}}
    PLAN["Plan<br/>Research Agent writes the spec<br/>(designer first, if you ask)"]
    OK{{"You: approve the spec"}}
    DESIGN["Design<br/>UX Agent, if it has a UI"]
    BUILD["Build<br/>Dev Agent: tests, then code"]
    CHECK["Check<br/>CI, security scan,<br/>Review and Security Agents"]
    FIX["Fix<br/>Fix or UI Agent"]
    MERGE{{"You: merge"}}
    LIVE(["Live<br/>the issue closes"])

    IDEA --> GO --> PLAN --> OK
    OK --> DESIGN --> BUILD
    OK --> BUILD --> CHECK --> MERGE --> LIVE
    CHECK -. "/fix · /ui" .-> FIX -.-> CHECK
    LIVE -. "an error in production<br/>becomes a new issue" .-> IDEA

    classDef you fill:#fbe3ee,stroke:#c2185b,color:#000
    classDef agent fill:#e3f0fb,stroke:#1565c0,color:#000
    classDef state fill:#fff6d5,stroke:#b38f00,color:#000
    class GO,OK,MERGE you
    class PLAN,DESIGN,BUILD,CHECK,FIX agent
    class IDEA,LIVE state
```

Pink is you, blue is an agent, yellow is the issue. You decide three times;
agents do the rest, and none of them merges. Who does what:
[The agents](#the-agents); every workflow: [The workflows](#the-workflows). Setting it up for the first time? Go to
[Setup](#setup-start-small-add-as-you-need-it).

## What this gives you

| Piece | Where |
|---|---|
| Spec-driven workflow (specify → clarify → plan → tasks → implement) | [Spec Kit](https://github.com/github/spec-kit) `/speckit.*` commands, already in this repo, with [project rules](.specify/memory/constitution.md) every spec is checked against — see [docs/SETUP.md](docs/SETUP.md) |
| Roadmap: what to build, in what order, and its status | **GitHub Issues**, one per item, with labels as the status, kept right by [`roadmap.yml`](.github/workflows/roadmap.yml) — see [docs/ROADMAP.md](docs/ROADMAP.md) |
| How an item moves through the agents | See [docs/AGENTS.md](docs/AGENTS.md#raising-issues) |
| Research / UX / Dev / Review / Security / Fix / UI agents and the designer: how each works | [The agents](#the-agents), personas in [`.claude/agents/`](.claude/agents/), all of them in [docs/AGENTS.md](docs/AGENTS.md) |
| A Feature request form whose answers send the item to the right agents (designs first, research first, security, for a person) | [`feature-request.yml`](.github/ISSUE_TEMPLATE/feature-request.yml) and [`issue-fields.yml`](.github/workflows/issue-fields.yml), see [docs/LABELS.md](docs/LABELS.md#1b-labels-from-the-feature-request-form) |
| Agentic workflows (GitHub Agentic Workflows, `gh-aw`) | [`.github/workflows/agent-*.md`](.github/workflows/) |
| General-purpose PR review | [CodeRabbit](https://coderabbit.ai) via [`.coderabbit.yaml`](.coderabbit.yaml), or the free Groq-based [`ai-review.yml`](.github/workflows/ai-review.yml) — see [docs/CODE_REVIEW.md](docs/CODE_REVIEW.md) |
| Security scanning (SCA, secrets, SAST) to the Security tab | Trivy + Gitleaks + Semgrep in [`security.yml`](.github/workflows/security.yml) — see [docs/CODE_REVIEW.md](docs/CODE_REVIEW.md#free-review--security-stack) |
| A Security Agent that explains the scan on every PR, reviews what scanners miss, and triages open alerts weekly | [`agent-security.md`](.github/workflows/agent-security.md), see [Security Agent](#security-agent) |
| Real checks: lint, types, tests and build on every PR, with an optional Next.js starter and preview sites | [`ci.yml`](.github/workflows/ci.yml), [`starters/nextjs`](starters/nextjs/), see [docs/SETUP.md](docs/SETUP.md) |
| The app tried in a real browser on every PR, with pictures at phone and computer size | Playwright and [`ci.yml`](.github/workflows/ci.yml), see [docs/TESTING.md](docs/TESTING.md#browser-tests) |
| A big idea split into ordered issues, created only after you accept the list | `/split-idea` and [`plan-issues.yml`](.github/workflows/plan-issues.yml), see [docs/plans/README.md](docs/plans/README.md) |
| Corrections you repeat in reviews become short rules that every agent reads, after you accept them | `/lessons`, see [docs/CODE_REVIEW.md](docs/CODE_REVIEW.md#lessons-from-reviews) |
| Errors of the live app become issues, one per error, without private data (optional) | Sentry and [`production-errors.yml`](.github/workflows/production-errors.yml), see [docs/SETUP.md](docs/SETUP.md#errors-of-the-live-app-sentry-optional) |
| A short path for bugs: one page instead of a full spec, and a check that the new test fails without the fix | [Bug form](.github/ISSUE_TEMPLATE/bug.yml) and [`ci.yml`](.github/workflows/ci.yml), see [docs/ROADMAP.md](docs/ROADMAP.md#bugs-take-a-short-path) |
| What each item and month cost, on the issues and in Slack | [`cost-report.yml`](.github/workflows/cost-report.yml), see [docs/COSTS.md](docs/COSTS.md#the-cost-report) |
| Dependency updates every week, merged by you | [`dependabot.yml`](.github/dependabot.yml), see [docs/WORKFLOWS.md](docs/WORKFLOWS.md#dependency-updates-dependabot) |
| CI, deploy, perf, digest and agent milestones → Slack | Plain Actions workflows sharing one [`slack-notify` action](.github/actions/slack-notify/action.yml) |
| A Slack channel per spec: agent questions go to Slack, answers come back to the issue | [`spec-slack.yml`](.github/workflows/spec-slack.yml) and [`spec-slack-sync.yml`](.github/workflows/spec-slack-sync.yml) — see [A Slack channel per spec](#a-slack-channel-per-spec) |
| Pipeline docs | [docs/AGENTS.md](docs/AGENTS.md), [docs/WORKFLOWS.md](docs/WORKFLOWS.md), [docs/COSTS.md](docs/COSTS.md) |
| Every label, and what to do at each stage | [docs/LABELS.md](docs/LABELS.md) |
| Testing the workflows (sandbox repo, Slack, each level) | [docs/TESTING_WORKFLOWS.md](docs/TESTING_WORKFLOWS.md) |
| Every key, secret and variable | [Prerequisites](#prerequisites-everything-to-configure) and [`.env.example`](.env.example) |

## Prerequisites: everything to configure

One reference list of what has to exist before each level works. "Use this
template" copies files only: every item below is set up by hand, once per repo
unless it says otherwise. The levels in the next section walk through them in
order.

### Accounts and tools

| Item | Needed from | Notes |
|---|---|---|
| GitHub repo created from this template, with Actions enabled | Level 1 | Private repos use Actions minutes from your plan |
| [`gh`](https://cli.github.com/) CLI, signed in (`gh auth login`) | Level 1 | All commands below use it |
| Slack workspace where you can install apps | Level 2 | One workspace for all your apps |
| [`uv`](https://docs.astral.sh/uv/) | Upgrading Spec Kit only | Spec Kit v1.5.1 is already committed. See [SETUP.md](docs/SETUP.md#4-review-the-project-rules-spec-kit) |
| [`gh-aw`](https://github.github.com/gh-aw/) (`gh extension install github/gh-aw --pin v1.4.8`) | Level 3 | Only to recompile after editing `agent-*.md`; CI can compile for you |
| GitHub Copilot subscription (Pro or higher) | Level 3 | Runs all seven agents. Usage is billed to the token owner's Copilot AI credits |
| GitHub App for the agents | Level 4 | Permissions: Contents, Pull requests, Issues (read and write). See [docs/SETUP.md](docs/SETUP.md) step 6 |

### Repository secrets (`gh secret set NAME`)

| Secret | Needed from | Value |
|---|---|---|
| `SLACK_BOT_TOKEN` | Level 2 (bot) | `xoxb-…` from the Slack app. Same value for every app |
| `SLACK_WEBHOOK_URL` | Level 2 (webhook) | Only if you don't use the bot token |
| `COPILOT_GITHUB_TOKEN` | Level 3 | Fine-grained token with "Copilot Requests: Read", owned by the account whose Copilot plan pays. The only AI secret the agents need |
| `AGENT_APP_PRIVATE_KEY` | Level 4 | The GitHub App's private key (`.pem` contents) |
| `AGENT_TRIGGER_TOKEN` | Optional | Starts the UX Agent by itself when a spec merges. Fine-grained token of a maintainer, this repo only, "Issues: Read and write". Without it you add `needs-ux` by hand |

### Repository variables (`gh variable set NAME --body …`)

| Variable | Needed from | Value |
|---|---|---|
| `SLACK_HOME_CHANNEL` | Level 2 (bot) | Channel ID (`C…`) of the app's home channel |
| `SLACK_USER_MAP` | Level 2, required at Level 5 | `{"github-login":"U…","team:core":"S…"}`. Decides who gets mentioned and who may answer in Slack |
| `SLACK_REVIEWERS` | Level 2 (optional) | User or group ID pinged for reviews |
| `SLACK_APPROVERS` | Level 2 (optional) | User or group ID pinged for approvals and invited to spec channels |
| `AGENT_APP_CLIENT_ID` | Level 4 | The GitHub App's client ID |
| `SLACK_APP_PREFIX` | Level 5 | Short app name, such as `shop`. Defaults to the repo name |
| `SLACK_SPEC_CHANNEL_PRIVATE` | Level 5 (optional) | `true` for private spec channels |
| `SLACK_CHANNEL_SPECS` | Level 2 (optional) | Channel ID for spec alerts and the daily spec digest. See [Channels by topic](#channels-by-topic) |
| `SLACK_CHANNEL_PRS` | Level 2 (optional) | Channel ID for PR and review alerts and the daily PR digest |
| `SLACK_CHANNEL_CICD` | Level 2 (optional) | Channel ID for CI, deploy and benchmark results |
| `ROADMAP_STREAMS` | Roadmap (optional) | Your streams of work, such as `app, website`. **Setup labels** creates a label for each |
| `SECURITY_AGENT` | Level 3 (optional) | `on` to have the Security Agent review every PR and triage alerts weekly. Off by default, costs AI credits. See [docs/AGENTS.md](docs/AGENTS.md#the-security-agent) |
| `AUTO_FIX_ATTEMPTS` | Level 4 (optional) | `1`, `2` or `3`: how often the Fix Agent may repair a failed check of an agent's PR by itself. Off by default, costs AI credits. See [docs/AGENTS.md](docs/AGENTS.md#automatic-fixes) |
| `SENTRY_AUTH_TOKEN` (secret), `SENTRY_ORG`, `SENTRY_PROJECT`, `SENTRY_URL` | Errors of the live app (optional) | Read errors from Sentry. See [docs/SETUP.md](docs/SETUP.md#errors-of-the-live-app-sentry-optional) |
| `COST_REPORT` | Level 3 (optional) | `on` to post agent costs on the issues of a public repo, `off` to stop them in a private one. See [docs/COSTS.md](docs/COSTS.md#the-cost-report) |
| `SLACK_SPEC_THREADS` | Level 5 (optional) | `true` to post agent questions as threads in `SLACK_CHANNEL_SPECS` instead of one channel per spec |

### Credentials: who does what

Five credentials, each with one job. The agents never talk to Slack, and no
credential can approve or merge a PR.

| Credential | What it is | Its jobs |
|---|---|---|
| **GitHub App bot** (`AGENT_APP_CLIENT_ID` + `AGENT_APP_PRIVATE_KEY`, Level 4) | The agents' identity once they leave staged mode, shown as `your-app[bot]`. Its tokens last an hour and work only on repos you install it on | Carries out what the agents produce: opens the Research, UX and Dev PRs, pushes Fix and UI commits, posts their comments, labels and replies. Because it's a separate identity, these actions start CI, the Review Agent and the Slack alerts, and you can approve its PRs |
| **`GITHUB_TOKEN`** | Created by GitHub for every run and expires with it. You never set it | Everything else on GitHub: checkout, the Review Agent's comments, CI and security scans, Setup labels, the skills check and weekly update PR, the roadmap labels and agent starts, the Slack sync's answer comment and agent restart, failure issues. Inside an agent run it is read-only while the AI works. In staged mode it also applies the agents' output |
| **`AGENT_TRIGGER_TOKEN`** (optional) | Your fine-grained token, Issues only | One job: when a spec that needs UI merges, adds `needs-ux` as you, so the UX Agent starts and passes its role check |
| **`COPILOT_GITHUB_TOKEN`** (Level 3) | Your Copilot account | Runs and pays for the AI in all seven agents. Can't change anything in the repo |
| **`SLACK_BOT_TOKEN`** (Level 2) | The Slack bot | Every Slack message, sent by plain workflows (no AI): `agent-notify.yml` (agent started, PRs, reviews), `spec-slack.yml` and `spec-slack-sync.yml` (questions and answers), `agent-ux-trigger.yml`, `ci.yml`, `deploy.yml`, `perf.yml`, `project-digest.yml` (digests) |

#### What each one can and can't do

Each credential gets only the access its job needs. If one leaks, the damage
stops at that row.

| Credential | Can do | Can't do | Lasts | If it leaks |
|---|---|---|---|---|
| **GitHub App bot** | Read and write code, issues and pull requests, only on the repos you installed it on. Its actions start other workflows | Touch repos it isn't installed on, change settings, secrets or workflow files, or act as you. The agents have no approve or merge step, and `main` requires your approval | Each token: 1 hour. The private key until you delete it | Someone can mint tokens with the App's permissions on its repos. Delete the key on the App's page and generate a new one |
| **`GITHUB_TOKEN`** | Whatever the workflow's `permissions:` block grants, on this repo only. Agents get read-only access while the AI runs | Start other workflows with a push, PR or label (GitHub blocks this to prevent loops), reach other repos, or outlive the job | Until the job ends | Little: it expires with the run, and GitHub masks it in logs |
| **`AGENT_TRIGGER_TOKEN`** | Read and write issues as you on the repos you picked: comments, labels, closing. Its labels start workflows | Read or change code, open or merge PRs, or read secrets | Its expiry date (90 days suggested) | Someone can add labels as you, including `ready-for-spec` or `spec-approved`, which start agents and spend credits. Revoke it in Settings → Developer settings |
| **`COPILOT_GITHUB_TOKEN`** | Make Copilot requests billed to your plan | Read or write any of your private repos | Its expiry date | Someone can spend your Copilot credits. Revoke it |
| **`SLACK_BOT_TOKEN`** | Post as the bot; create, rename and archive channels; read messages and reactions in channels the bot is in | Read channels it isn't in, act as a person, or touch GitHub | Until you rotate it | Someone can post as the bot and read its channels. Regenerate it in the Slack app settings |
| **`SLACK_WEBHOOK_URL`** (instead of the bot) | Post to one channel | Read anything, or post elsewhere | Until you remove it | Someone can post to that channel |
| **`SENTRY_AUTH_TOKEN`** (optional) | Read the live app's errors in Sentry, with their messages | Change anything in Sentry, or reach GitHub | Until you delete the integration | Someone can read your errors: delete its token in Sentry and create a new one |
| **`GROQ_API_KEY`** (optional) | Call Groq's API for the free AI review | Anything on GitHub or Slack | Until you revoke it | Someone can use your Groq quota |

**Why not one token for everything?** A single token powerful enough for every
job could write code, edit issues, spend Copilot credits and post to Slack,
so one leak would expose all of it. GitHub's own rules also force a split.
`GITHUB_TOKEN` can't start the next workflow. A personal token makes you the
author of the agents' PRs, so you couldn't approve them. And the App's labels
count as a bot, which the UX Agent refuses.

**Why an App and not a token?** GitHub doesn't let anything done with
`GITHUB_TOKEN` start other workflows, so an agent PR opened with it gets no CI,
no review and no Slack alert. A personal token from your own account fixes
that, but then the agent's PRs are yours and you can't approve them under the
`main` ruleset. An App is a bot identity with no code or server: you register
it once and can install it on every repo made from this template.

**Why `AGENT_TRIGGER_TOKEN` is a personal token:** the UX Agent only accepts a
`needs-ux` label from an admin, maintainer or writer. A label added by the App
counts as the bot and would be refused.

**One feature, once live:**

1. You add `ready-for-spec`. The Research Agent runs (Copilot pays, `GITHUB_TOKEN`
   reads) and the App opens the spec PR. The Slack bot posts the alert.
2. The App's PR starts CI with `GITHUB_TOKEN`; the Slack bot posts the result.
3. You merge it. `AGENT_TRIGGER_TOKEN` adds `needs-ux`; the Slack bot posts
   "UX Agent started".
4. The App opens the `ux:` PR. You merge it and add `spec-approved`.
5. The App opens the `feat:` PR, which starts CI and the Review Agent.
6. You comment `/fix`; the App pushes a commit, and CI and review run again.
7. You approve and merge.

### Repository settings

| Setting | Needed from | How |
|---|---|---|
| Labels | Level 3 | Run the **Setup labels** workflow once (Actions tab) |
| `main` protected: PRs need 1 approval and passing checks | Level 3 | Settings → Rules → Rulesets. Agents cannot approve, so merges stay with you |
| Project rules reviewed (`.specify/memory/constitution.md`) | Level 3 | Included with the template; make them yours. Spec Kit itself is already committed |
| GitHub App installed on the repo; `github-app:` uncommented and `staged: true` removed in `agent-*.md`; lock files recompiled and committed | Level 4 | See [docs/SETUP.md](docs/SETUP.md) step 6 |
| Ruleset on `main`: pull request with one approval, `test` check required | Level 4 | Settings → Rules. Agents never approve or merge |
| GitHub Actions allowed to create workflow runs and to enable/disable workflows | Level 5 | Default for `GITHUB_TOKEN`; the Slack workflows request `actions: write` themselves |
| CodeRabbit app | Optional | [docs/CODE_REVIEW.md](docs/CODE_REVIEW.md) |
| `GROQ_API_KEY` secret for the free AI review | Optional | [docs/CODE_REVIEW.md](docs/CODE_REVIEW.md#free-review--security-stack) |

### Slack (once per workspace, then per app)

| Item | Needed from | How |
|---|---|---|
| Slack app "Spec Bot" with bot scopes `chat:write`, `channels:manage`, `channels:read`, `channels:history`, `reactions:read` (+ `usergroups:read` to invite groups, `groups:*` for private channels) | Level 2 (bot) | Once per workspace. See [Setting up the Slack app](#setting-up-the-slack-app) |
| Home channel per app, such as `#shop`, with the bot invited (`/invite @Spec Bot`) | Level 2 (bot) | Once per app |
| Slack member IDs of everyone who should answer questions, in `SLACK_USER_MAP` | Level 5 | Profile → ⋮ → Copy member ID |
| Those people have write access to the GitHub repo | Level 5 | Needed to restart the agent from Slack |

### Check it works

Test in a throwaway repo made from this template, with a test Slack channel.
The full guide, with every workflow and what to configure for it, is
[docs/TESTING_WORKFLOWS.md](docs/TESTING_WORKFLOWS.md).

| Level | Test | Expect |
|---|---|---|
| Roadmap | Dispatch **Roadmap** | A green run; its log says what it corrected and started |
| 2 | Dispatch **Project Digest** | A message in the home channel |
| 3 | Open a **Feature request** issue and add `ready-for-spec` | A Research Agent run with previews in its summary |
| 4 | Add `ready-for-spec` again | A draft `spec:` PR and a Slack alert |
| 5 | Open a deliberately vague feature request | A `#<prefix>-spec-<n>-…` channel with one message per question; reply `done` and the answers reach the issue within ~10 minutes |

## Setup: start small, add as you need it

"Use this template" copies the files, but **not** secrets, variables, labels,
environments or rulesets. Each level below works on its own.

### Level 1: CI only (no configuration)

CI, the digest and the script tests run as they are. To start with a working
Next.js app and its tests, run this in your clone:

```bash
bash .github/scripts/use-starter.sh nextjs
```

Another stack, preview sites and deployment: [docs/SETUP.md](docs/SETUP.md),
step 2. `perf.yml` still has a `TODO` step for your own benchmark.

### Level 2: Slack (one secret)

Pick one. The bot token is the better choice, and Level 5 needs it.

**Bot token (recommended).** Create the Slack app once per workspace, as
described in [Setting up the Slack app](#setting-up-the-slack-app). Then set
the token and this app's home channel (invite the bot to it with
`/invite @Spec Bot`):

```bash
gh secret set SLACK_BOT_TOKEN
```

```bash
gh variable set SLACK_HOME_CHANNEL --body "C0123HOME"
```

**Incoming webhook (simplest).** Create a
[Slack incoming webhook](https://api.slack.com/messaging/webhooks). It can
only post to one channel:

```bash
gh secret set SLACK_WEBHOOK_URL
```

If both are set, the bot token is used.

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
2. Read the project rules in
   [`.specify/memory/constitution.md`](.specify/memory/constitution.md) and make
   them yours. Every spec, plan and build is checked against them.
   [Spec Kit](https://github.com/github/spec-kit) v1.5.1 is already in this repo,
   so there is nothing to install. To change the rules, in Claude Code:

   ```
   /speckit.constitution <what to add, change or remove>
   ```

   Commit the result through a pull request. Upgrading Spec Kit:
   [docs/SETUP.md](docs/SETUP.md#4-review-the-project-rules-spec-kit).

3. Add one secret: a fine-grained token with the account permission
   "Copilot Requests: Read". All seven agents run on GitHub Copilot with it.

   ```bash
   gh secret set COPILOT_GITHUB_TOKEN
   ```

4. Protect `main` so merges need your approval (Settings → Rules → Rulesets,
   see [SETUP.md](docs/SETUP.md)).
5. Open a **Feature request** issue, add `ready-for-spec`, and read the preview in the run summary.

### Level 4: agents that write

Create a GitHub App, uncomment `github-app:` and remove `staged: true` in the
agent workflows, run `gh aw compile`, and commit the lock files. Add a ruleset
on `main` requiring your approval. Steps are in [docs/SETUP.md](docs/SETUP.md).

### Level 5: a Slack channel per spec

Needs Level 2 with a bot token, and Level 4 (labels added by the agent only
trigger other workflows once the GitHub App is set up). Then set:

```bash
gh variable set SLACK_APP_PREFIX --body "shop"
```

```bash
gh variable set SLACK_USER_MAP --body '{"your-github-login":"U0123ABC"}'
```

Only people in `SLACK_USER_MAP` can answer, and they need write access to the
repo. The next time the Research Agent has questions, a channel such as
`#shop-spec-12-promo-codes` appears. See
[A Slack channel per spec](#a-slack-channel-per-spec).

### Roadmap (from Level 3)

Nothing to connect: the roadmap is this repo's issues, and their labels are the
status.

1. Name your streams of work, if you have more than one:

   ```bash
   gh variable set ROADMAP_STREAMS --body "app, website"
   ```

2. Run **Setup labels** once. It also creates the stream labels:

   ```bash
   gh workflow run setup-labels.yml
   ```

3. Open a small **Feature request** issue. It starts as an `idea`. Add
   `ready-for-spec`.

   **Expect:** within a minute the label becomes `spec-being-written` and a
   Research Agent run starts. Until you finish Level 4 the agents only preview,
   so it stays there.

On a public repo everyone can read the issues. Rules, the optional Projects
board and how to move an existing roadmap here:
[docs/ROADMAP.md](docs/ROADMAP.md).

## Using it day to day

| You do | The system does |
|---|---|
| Open a Feature request; it is an `idea` | Nothing yet |
| Add `ready-for-spec` | The Research Agent starts, one spec at a time per stream |
| Answer when `waiting-for-you` appears, on the issue or in Slack | The Research Agent continues |
| Merge the spec PR. If the feature has a UI, merge its `ux:` design PR too | That approves the spec, and the Dev Agent starts |
| Review and merge the build PR | The item becomes `live` and closes |

You can also approve a spec by adding `spec-approved` to the issue.
[The full flow](#the-full-flow-start-to-end) lists every step,
[docs/ROADMAP.md](docs/ROADMAP.md) the rules, and
[docs/LABELS.md](docs/LABELS.md) what each label does.

## The agents

Seven agents run in GitHub Actions, each a GitHub Agentic Workflow
(`.github/workflows/agent-*.md`, compiled to `*.lock.yml`) with a persona in
[`.claude/agents/`](.claude/agents/); the designer runs in a Claude Code session.
All run on GitHub Copilot through `COPILOT_GITHUB_TOKEN`, in a sandboxed job
with a read-only token. They never write to GitHub directly: they propose
outputs (a PR, a comment, a label), threat detection scans them, and only then
does a separate job apply them. While `staged: true` is set, nothing is applied
and the proposals only appear in the run summary.

How they hand work to each other:

```mermaid
flowchart LR
    ISSUE[("Issue<br/>(Feature request form)")]

    subgraph CHAT["You ask in a Claude Code session"]
        SPLIT["/split-idea"]
        DES["Designer"]
    end

    subgraph GHA["GitHub Actions start them"]
        RES["Research Agent"]
        UX["UX Agent"]
        DEV["Dev Agent"]
        REV["Review Agent"]
        SEC["Security Agent"]
        FIX["Fix Agent"]
        UI["UI Agent"]
    end

    YOU1{{"You approve the spec"}}
    YOU2{{"You review and merge"}}
    LIVE(["Live"])

    SPLIT -- "plan PR, merged:<br/>one issue per item" --> ISSUE
    ISSUE -- "needs-design" --> DES
    DES -- "design PR, merged:<br/>the choice" --> RES
    ISSUE -- "ready-for-spec" --> RES
    RES -- "spec PR<br/>(+ research.md)" --> YOU1
    YOU1 -- "ux-required" --> UX
    UX -- "ux PR, merged" --> DEV
    YOU1 -- "no UI" --> DEV
    DEV -- "build PR" --> REV
    DEV -- "build PR" --> SEC
    REV -- "review" --> YOU2
    SEC -- "security comment" --> YOU2
    YOU2 -- "/fix" --> FIX
    YOU2 -- "/ui &lt;command&gt;" --> UI
    FIX -- "commit" --> REV
    UI -- "commit" --> REV
    YOU2 -- "merge" --> LIVE
```

All of it in one place, with the rules of each agent: [docs/AGENTS.md](docs/AGENTS.md).

| Agent | Starts when | Reads | Produces | Model | Credit cap (run / day) |
|---|---|---|---|---|---|
| **Research** | `ready-for-spec` on an issue, when its stream is free | The issue and its comments, the codebase | `specs/NNN-slug/` (spec, plan, tasks) as a draft `spec:` PR, or a round of questions | `sonnet` | 150 / 400 |
| **UX** | `needs-ux`, added automatically when a spec that needs UI merges; or on a Design guideline issue | The spec, `DESIGN.md`, the existing front end | `ux.md` and HTML mockups as a draft `ux:` PR, or design questions; `DESIGN.md` + `PRODUCT.md` for a design guideline | `sonnet` | 150 / 300 |
| **Dev** | The spec PR is merged or `spec-approved` is added, the design (if any) is merged, and the stream is free | The spec, `ux.md`, the codebase | Code and tests as a draft `feat:` PR | `sonnet` | 500 / 800 |
| **Review** | A `feat:` or `agent-generated` PR is opened or updated | The diff, the spec, `ux.md` | One review comment per criterion, plus inline comments. Never approves | `gpt-5` | 50 / 300 |
| **Fix** | A maintainer comments `/fix` (plus optional instructions) on a PR | Unresolved review comments, the spec | A commit on the same PR branch, a reply on each comment, a summary table | `sonnet` | 150 / 400 |
| **UI** | A maintainer comments `/ui <command>` on a PR | The PR's UI files, `DESIGN.md`, `ux.md` | `audit`/`critique`: findings as a comment. Other commands: a commit on the PR branch | `sonnet` | 150 / 300 |
| **Security** | A PR opened or updated, after its Security scan; the weekly scan | The scan results, the diff, the repo's open alerts | One PR comment: findings with severity, standard and fix. Weekly: alerts and fix suggestions in the Security tab | `gpt-5` | 100 / 300 |

**Before the spec (optional):** for an issue with a screen, ask the **designer** in a
Claude Code session: "Use the designer agent for #12". You compare two or three working
designs in a pull request and merge the one you choose; the spec is built on it.
Answer "show me designs" on the Feature request form and the roadmap reminds you.
It also reviews a page ("Use the designer agent to review the checkout page") and
writes the first `DESIGN.md` of a new project. It is
not one of the seven agents above: no workflow starts it, and it uses your Claude plan
instead of Copilot credits. See [docs/design/README.md](docs/design/README.md).

### How an agent is picked and started

The **Roadmap** workflow starts the Research and Dev Agents, so they run in the
right order and never twice. The other agents each listen for one event.
**What you do decides which agent runs**:

| You do | Workflow event | Agent that runs | Who can start it |
|---|---|---|---|
| Add `ready-for-spec` to an issue | label, through `roadmap.yml` | Research | admin, maintainer, write |
| Merge a spec PR whose `spec.md` says "UI/UX design: required". **Start UX Agent** (`agent-ux-trigger.yml`) then adds `needs-ux`, or comments asking you to. You can also add `needs-ux` yourself, or answer a **Design guideline** issue and add it there | label on an issue | UX | admin, maintainer, write |
| Merge the spec PR (and the UX PR, if there is one), or add `spec-approved` to the issue | merge or label, through `roadmap.yml` | Dev | admin, maintainer |
| Open or update a PR titled `feat: …` or labeled `agent-generated` | PR opened, updated or reopened | Review | admin, maintainer, write |
| Comment `/fix` (plus optional focus) on a PR or a review comment | PR comment | Fix | admin, maintainer |
| Comment `/ui <command>` on a PR | PR comment | UI | admin, maintainer |
| With the variable `SECURITY_AGENT` on: open or update a PR; the agent waits for the **Security scan** of that commit, then reviews. Or wait for the weekly scan. Or run it by hand with a PR number | workflow run | Security | admin, maintainer, write |
| Answer the Feature request form | issue opened, through `issue-fields.yml` | None: it adds labels that hold the item back (`needs-design`, `for-a-person`) or ask for more (`needs-research`, `security-review`) | anyone; the priority only from write access |
| Ask in a Claude Code session: "Use the designer agent for #12", "Use the security agent on PR 31" | none | Designer, Security | you, with your Claude plan |

- **To run an agent again**, add its label again: `ready-for-spec`,
  `spec-approved` or `needs-ux`. For example after answering its questions.
- **Wrong person or wrong command: no run.** A trigger from someone without
  the role, or a comment whose command doesn't match (every PR comment wakes
  both Fix and UI), skips in seconds and costs no credits.
- **Every run has the same stages:** check the role → build the prompt
  (workflow instructions + persona in `.claude/agents/` + the issue or PR) →
  install the vetted design skills → run Copilot in a firewalled sandbox that
  allows only the listed shell commands and hosts → scan its output for
  threats → apply the output (PR, comment, label, push). With
  `staged: true` the last stage only previews.

### Spec Kit commands by agent

Spec Kit's commands are prompt files committed under
`.claude/skills/speckit-*/SKILL.md`. **The agent runs them itself:** Copilot
opens the file and follows it. Nothing installs Spec Kit on the runner.

| Who | When | Spec Kit commands, in order |
|---|---|---|
| **You**, once per repo | Setup ([Level 3](#level-3-agents-in-preview-mode)) | `/speckit.constitution` (Claude Code), to make the rules yours. `specify init` is already done |
| **Research Agent** | `ready-for-spec` | `/speckit.specify` → `/speckit.clarify` (if questions remain: asks them and stops) → `/speckit.plan` → `/speckit.tasks` → `/speckit.checklist` (security or compliance features only) |
| **Dev Agent** | `spec-approved` | `/speckit.analyze` (stops if it finds a gap) → `/speckit.implement` |
| **UX, Review, Fix, UI Agents** | | None. They work from the files Spec Kit left behind (`spec.md`, `plan.md`, `tasks.md`). |
| **Nobody, automatically** | | `/speckit.converge` (optional, local) |

### Skills by agent

Skills are instructions the agent reads before it works. The third-party skills
(design, testing, debugging, security) are installed fresh on every run from [`.claude/skills.lock.json`](.claude/skills.lock.json)
(see [Design guideline, components and skills](#design-guideline-components-and-skills)).

| Agent | Skills it reads |
|---|---|
| **Research** | Spec Kit: `speckit-specify`, `-clarify`, `-plan`, `-tasks`, `-checklist`. No design skills: it only decides whether UI/UX design is required and that the plan uses shadcn/ui. |
| **UX** | `shadcn` (`SKILL.md`, `rules/*`, `customization.md`); `impeccable` (`SKILL.md`, `craft-floor`; `shape` and `operate` for new screens; `audit` and `critique` for existing ones; `init` and `document` for a design guideline); `frontend-design` for visual direction; `web-design-guidelines` to check the mockups. It lists every skill file it read at the end of `ux.md`. |
| **Dev** | Spec Kit: `speckit-analyze`, `speckit-implement`. `test-driven-development` (each criterion's test first) and `verification-before-completion` (no claim without a run); `react-best-practices` for React and Next.js. `shadcn` (`SKILL.md`, `rules/*`) to build; `frontend-design` only where `ux.md` leaves something open; `impeccable` `polish` as the final pass; `web-design-guidelines` to check the UI code. |
| **Review** | `web-design-guidelines` and `shadcn` (`SKILL.md`, `rules/*`), plus `DESIGN.md`, to review UI changes; `react-best-practices` for React and Next.js code. |
| **Security** | `differential-review` (review a change by risk) and `agentic-actions-auditor` (workflow and agent changes). Names OWASP Top 10, OWASP ASVS, CWE and CVSS for each finding. |
| **Fix** | `receiving-code-review` (check a comment before acting on it), `systematic-debugging` (root cause first) and `verification-before-completion`; `shadcn` and the `impeccable` command that matches each UI comment (via `DESIGN_SKILLS.md`). |
| **Designer** | `impeccable` (`craft-floor`, `critique`, `audit`, `init`, `document`), `frontend-design`, `shadcn`, `web-design-guidelines`. |
| **UI** | `impeccable` (`SKILL.md` plus the reference file for the command you typed) and `shadcn` (`SKILL.md`). |

`gha-ci-failure-triage` in `.claude/skills/` is a repo convention for people
editing workflows with Claude Code; no agent uses it.

### Research Agent

Turns a feature request into a Spec Kit spec. It runs `/speckit.specify` and
`/speckit.clarify`. If material questions remain, it asks them all in one
comment and adds `waiting-for-you`; you answer in Slack or on the issue and
it runs again. Otherwise it runs `/speckit.plan` and `/speckit.tasks`, and ends
`spec.md` with a **UI/UX** section that says whether design is required. It
opens a draft `spec:` PR and adds `spec-pr-raised`, plus `ux-required` when the
feature changes anything a person sees or uses in a graphical interface.

### UX Agent

Designs the front end before any UI code is written. When a spec PR whose
UI/UX section says "required" merges, **Start UX Agent** adds `needs-ux` for
you (this needs the `AGENT_TRIGGER_TOKEN` secret; without it, it comments and
posts to Slack asking you to add the label). The agent reads `DESIGN.md`, the
shadcn rules and the existing components. For new screens it uses impeccable's
`shape` and `craft-floor`; for changes to existing screens it first runs
impeccable's `audit` and `critique` and records the findings. Then it writes `specs/NNN-slug/ux.md` (user flows, screens, every state with its
copy, components, accessibility to WCAG 2.2 AA, responsive behaviour, design
tokens, and front-end acceptance checks) and one self-contained HTML mockup per
screen under `mockups/`. It opens a draft `ux:` PR and adds `ux-in-review`. If
it needs a decision only a person can make, it asks on the issue instead; you
answer and re-add `needs-ux`.

It runs once, before the Dev Agent, and adds to the spec folder rather than
rewriting it: `spec.md`, `plan.md` and `tasks.md` stay as merged. If the design
shows the spec is missing something, it asks on the issue instead of editing
the spec. It may also adjust `DESIGN.md` (for example a token that fails
contrast); that change shows in the same PR, so check it in review. The Dev
Agent waits until the `ux:` PR is merged, then builds from `ux.md` and the
mockups as written.

### Dev Agent

Implements the approved spec with `/speckit.analyze` and `/speckit.implement`,
writes tests for every acceptance criterion, runs them, and opens a draft
`feat:` PR that closes the issue. It stops with a comment if the issue is
blocked, there is no spec, `/speckit.analyze` finds a gap, or the spec needs UX
and `ux.md` is not merged yet; it then adds `on-hold`. UI work follows `ux.md` and the mockups exactly, built with
shadcn/ui components and the `DESIGN.md` tokens, with impeccable's `polish` as
the last pass.

### Review Agent

Reviews every agent PR against its spec, on a different model family from the
author so it does not share the same blind spots. It marks each acceptance
criterion (and each UX check, when `ux.md` exists) as met or unmet, flags
security issues, scope creep and weakened tests, and leaves inline comments. It
only comments: a human approves and merges.

### Fix Agent

Closes the loop on review feedback. Comment `/fix` on a PR, optionally with what
to focus on (`/fix only the error handling`). It reads every unresolved review
thread from any reviewer, checks each against the spec, fixes what is in scope,
runs the tests, and pushes one commit to the PR branch. It replies on each
comment it acted on and posts a table of every comment as fixed, not changed
(with the reason), or needs a person. The spec wins over a comment, and it
never deletes or weakens tests. Only admins and maintainers can start it.

It can also repair a failed `test` check by itself, up to a number of attempts you
choose. That is off by default: [docs/AGENTS.md](docs/AGENTS.md#automatic-fixes).

### UI Agent

Refines the UI in an open PR with one impeccable command. Comment
`/ui <command> [what to focus on]`, for example `/ui audit`, `/ui critique`,
`/ui polish the settings form`, `/ui harden`, `/ui adapt`. `audit` and
`critique` change nothing and reply with findings, each with the `/ui` command
that would fix it; `polish`, `layout`, `typeset`, `colorize`, `clarify`,
`adapt`, `harden`, `distill`, `quieter`, `bolder`, `animate` and `onboard`
push one commit to the PR branch. It works only on UI files the PR changes,
keeps to shadcn/ui and `DESIGN.md`, and never overrides a merged `ux.md`. Only
admins and maintainers can start it.

### Security Agent

Runs after the **Security scan** (Trivy, Gitleaks, Semgrep in `security.yml`)
and explains it: which findings matter, which are false positives, and what the
change does that no scanner catches, such as a widened workflow permission, an
agent that may now run more commands, a new dependency or a removed check. On a
PR it leaves one comment, replaced on each push, with the severity, file and
line, the standard (CWE, OWASP) and the fix; comment `/fix` to have it applied.
After the weekly scan of `main` it triages the open code-scanning, secret and
Dependabot alerts and adds fix suggestions in the **Security** tab. It never
repeats a secret, never dismisses an alert and never puts an open problem in a
public issue. More: [docs/AGENTS.md](docs/AGENTS.md#the-security-agent).

### Design guideline, components and skills

- **`DESIGN.md`** at the repo root is the design guideline every front-end
  agent follows. When you run **Setup labels** on a new repo without one, it
  opens a "Choose a design guideline" issue: pick a shadcn/ui preset, your
  brand, a public design system or "let the UX Agent propose", answer a few
  questions, and add `needs-ux`. The UX Agent writes `DESIGN.md` and
  `PRODUCT.md` as a `ux:` PR. Later: **New issue → Design guideline**.
- **shadcn/ui** is the component library for everything the agents build or
  refine. Mockups name the shadcn component for each element, the Dev Agent
  adds components with `npx shadcn@latest add`, and review checks the shadcn
  rules.
- **Skills are dependencies, not copies.**
  [`.claude/skills.lock.json`](.claude/skills.lock.json) pins each skill to a
  repository, commit and content hash, and every agent run installs them first
  (`python3 .github/scripts/skills.py install`; run it locally for Claude Code).
  Point an entry at your fork to customize it.

| Skill | From | Used for |
|---|---|---|
| `impeccable` | pbakaus/impeccable | New screens (`shape`, `craft-floor`), refining existing ones (`audit`, `critique`, then `polish`, `layout`, `typeset`, `colorize`, `clarify`, `adapt`, `harden`, ...), writing `DESIGN.md` |
| `shadcn` | shadcn-ui/ui | Which component to use and how to compose it |
| `web-design-guidelines` | Vercel | Checking mockups, UI code and PRs |
| `frontend-design` | Anthropic | Visual direction for new surfaces |

**Vetting.** **Skills vet** runs on every change to the lock file: allowlisted
source, full commit SHA, content hash, then a scan for hidden Unicode,
instructions in HTML comments, prompt injection, secret reads, exfiltration,
pipe-to-shell, encoded payloads, bundled scripts and `allowed-tools` grants,
plus Gitleaks and Semgrep. A blocking finding fails the check and the agents
refuse to start; its tests prove a planted bad skill is blocked. **Skills
update** checks upstream weekly and opens a PR with the diff; nothing changes
until you merge it. The gate helps your review; it doesn't replace reading the
diff. Details: [`DESIGN_SKILLS.md`](.claude/skills/DESIGN_SKILLS.md).

## The full flow, start to end

The [diagram at the top](#how-it-works) is the whole flow; how the agents hand
work to each other is under [The agents](#the-agents), and which workflow
starts what under [The workflows](#the-workflows).

Where you are involved, and nowhere else:

| Step | You do | Label | Slack (with channels by topic) |
|---|---|---|---|
| Once per repo | Answer the "Choose a design guideline" issue, add `needs-ux`, merge the `ux:` PR with `DESIGN.md` | `design-system`, `needs-ux` | |
| Start | Open a Feature request issue; add `ready-for-spec` when you want it | `idea` (added by the template), `ready-for-spec` | |
| Questions | Answer in the specs channel thread, then reply `done`; or answer on the issue and add `ready-for-spec` again | `waiting-for-you` | Specs: one message per question |
| Spec approval | Review and merge the `spec:` PR, or add `spec-approved` | `spec-pr-raised`, `spec-approved` | Specs: "Spec ready for review" |
| Design (UI features) | Review and merge the `ux:` PR (`needs-ux` is added when the spec merges, or add it yourself) | `ux-required`, `needs-ux`, `ux-in-review` | Specs: "UX Agent started", "UX design ready for review" |
| Build | Nothing: it starts after the approval | `being-built`, then `build-pr-raised` | PRs: "PR opened" |
| Review | Read the Review Agent's review; comment `/fix` to have comments addressed, `/ui <command>` to refine the UI | | PRs: review submitted; CI/CD: CI result |
| Merge | Approve and merge | `live` | CI/CD: deploy result |
| Every weekday | Read the digests | | General: everything; Specs: questions waiting, specs and UX in review; PRs: open PRs and who they wait on |

Priorities, streams and what goes first: [docs/ROADMAP.md](docs/ROADMAP.md).
See
[docs/LABELS.md](docs/LABELS.md) for every label and what to do at each stage.

## The workflows

Seven workflows are agents and cost AI credits; the others are plain scripts with
tests, which move the labels, start the agents and run the checks. What starts
what:

```mermaid
flowchart LR
    subgraph EV["What happens"]
        E1["Issue opened"]
        E2["Label added"]
        E3["PR opened or updated"]
        E4["PR comment<br/>/fix · /ui"]
        E5["PR merged"]
        E6["On a schedule"]
    end

    subgraph PLAIN["Plain workflows (no AI)"]
        IF["issue-fields"]
        RM["roadmap"]
        UXT["agent-ux-trigger"]
        CI["ci"]
        SCAN["security"]
        AF["auto-fix"]
        PI["plan-issues"]
        SL["spec-slack<br/>spec-slack-sync"]
        NT["agent-notify"]
        CR["cost-report"]
    end

    subgraph AG["Agents (Copilot)"]
        RES["agent-research"]
        DEV["agent-dev"]
        UX["agent-ux"]
        REV["agent-review"]
        SEC["agent-security"]
        FIX["agent-fix"]
        UI["agent-ui"]
    end

    E1 --> IF -- "routing labels" --> RM
    E2 --> RM
    RM -- "ready-for-spec" --> RES
    RM -- "spec-approved" --> DEV
    E5 --> UXT -- "needs-ux" --> UX
    E5 --> RM
    E5 --> PI
    E3 --> CI
    E3 --> SCAN -- "scan finished" --> SEC
    E3 --> REV
    CI -- "test failed" --> AF --> FIX
    E4 --> FIX
    E4 --> UI
    E2 -- "waiting-for-you" --> SL -- "answers, restart" --> RES
    E3 --> NT
    E6 --> RM
    E6 --> SCAN
    RES & DEV & UX -- "run finished" --> RM
    AG -. "run finished" .-> CR
```

Every workflow, what starts it and what it does: [docs/WORKFLOWS.md](docs/WORKFLOWS.md#every-workflow).

## How Spec Kit works

Each `/speckit.*` command does one job and leaves a file behind, and the next
command reads those files. The Research Agent runs the spec half, the Dev Agent
the build half, and you approve in between (pink). The agents run the commands
themselves by following the committed `.claude/skills/speckit-*/SKILL.md`
files; you only run `/speckit.constitution`, to set your rules. Which
agent runs which command: [Spec Kit commands by agent](#spec-kit-commands-by-agent). Front-end features get a UX design step between
the spec and the build (see [The agents](#the-agents)).

<p align="center">
  <img src="docs/images/spec-kit-flow.svg" width="820" alt="Spec Kit flow. Setup, once per repo: specify init installs the command files and templates; /speckit.constitution writes constitution.md. Spec, by the Research Agent on ready-for-spec: /speckit.specify creates the feature branch and spec.md; /speckit.clarify updates spec.md and sends open questions to the issue and the Slack channel; /speckit.plan writes plan.md, research.md, data-model.md and contracts/; /speckit.tasks writes tasks.md; /speckit.checklist optionally writes checklists. You merge the spec PR, which approves the spec. Build, by the Dev Agent: /speckit.analyze reports gaps and stops if any; /speckit.implement writes code and tests and opens a draft PR. The Review Agent comments and you merge.">
</p>

## Architecture

<p align="center">
  <img src="docs/images/architecture.svg" width="1000" alt="Animated architecture diagram in eight steps. 1: You add a label to an issue. 2: The roadmap workflow, plain Actions with no AI, reads the labels and picks what is ready. 3: It starts an agent run, which first passes a gate for role and budget. 4: The agent works in a read-only sandbox and calls GitHub Copilot; the API keys stay in a proxy out of its reach. 5: Threat detection screens its changes, and safe outputs apply them as draft PRs and comments. 6: The Slack workflows send questions to Slack and bring your answers back to the issue. 7: CI checks the PR, you merge it into main, and it deploys. 8: PR events let the roadmap workflow update the labels and close the issue.">
</p>

<details>
<summary>The same architecture as a Mermaid diagram, with every workflow</summary>

```mermaid
flowchart TB
    H["Humans:<br/>raise issues, label, approve, merge"]

    subgraph repo["GitHub repository"]
        IS["Issues + labels"]
        SRC["Personas, Spec Kit commands,<br/>specs/, code"]
        PR["Draft spec, ux and feat PRs"]
    end

    subgraph agentic["Agentic workflows (agent-*.md compiled to *.lock.yml)"]
        direction TB
        GATE["Activation: role check, daily budget"]
        AG["Sandboxed agent job<br/>read-only token, network firewall"]
        TD["Threat detection"]
        SO["Safe-outputs job<br/>staged = preview only"]
        GATE --> AG --> TD --> SO
    end

    PROXY["API proxy<br/>holds model credentials"]
    MODELS["GitHub Copilot<br/>sonnet: Research, UX, Dev, Fix<br/>gpt-5: Review"]

    subgraph plain["Plain GitHub Actions"]
        direction TB
        CI["ci, deploy, perf"]
        DG["project-digest, agent-notify"]
        SS["spec-slack, spec-slack-sync:<br/>channel per spec, answers back"]
        CC["gh-aw-compile:<br/>lock files up to date?"]
        NR["roadmap:<br/>labels right, starts agents"]
    end

    SL["Slack"]
    CR["CodeRabbit"]

    IS -->|"ready-for-spec,<br/>spec-approved"| NR
    NR -->|"status labels,<br/>questions"| IS
    NR -->|"starts Research and Dev"| GATE
    PR --> NR
    H --> IS
    H -->|"approve and merge"| PR
    IS -->|"needs-ux: UX Agent"| GATE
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
    IS -->|"waiting-for-you"| SS
    SS <-->|"questions out, answers in"| SL
    SS -->|"answers comment,<br/>restart Research Agent"| IS
```

</details>

How a run works:

1. A label or pull request event starts a workflow. Activation checks who
   triggered it and the budget.
2. The agent runs in a sandbox with a read-only token. Model credentials stay
   in the API proxy, not in the agent.
3. The agent can only *request* changes. Threat detection screens the requests,
   then a separate job applies them, or just previews them while staged.
4. CI, deploys, digests and Slack messages are plain Actions with no agent.

Safe outputs are further limited by file and label allowlists. The Review Agent
uses a different model from the one that wrote the code. See
[docs/WORKFLOWS.md](docs/WORKFLOWS.md).

## A Slack channel per spec

When the Research Agent has questions, they appear in a Slack channel just for
that issue. You answer there, and the answers are copied back to the issue
before the agent restarts. Everything about that spec, from questions to merge,
ends up in that one channel. The channel is archived when the issue closes.

### How it works

<p align="center">
  <img src="docs/images/slack-flow.svg" width="820" alt="Slack loop, top to bottom. You open a feature request. ready-for-spec starts the Research Agent, which posts questions and a draft spec on the issue, adds waiting-for-you and ends its run, so waiting costs no AI. The label starts spec-slack.yml, which creates the channel, invites people and posts Q1 and Q2. You answer in the threads, then reply done or react with a tick. The sync reads the threads every 10 minutes, posts an Answers from Slack comment on the issue and restarts the agent on your behalf. The agent continues from the draft to plan, tasks and a spec PR. PR, approval and review alerts go to the channel. When you close the issue, the channel is archived.">
</p>

Pink is you, blue is automation, the dashed arrow is the 10-minute check.

<details>
<summary>The same flow as an editable Mermaid diagram</summary>

```mermaid
sequenceDiagram
    autonumber
    actor You
    participant Issue as GitHub issue #35;12
    participant RA as Research Agent
    participant SS as spec-slack.yml
    participant Ch as Slack #35;shop-spec-12-promo-codes
    participant Sync as spec-slack-sync.yml

    You->>Issue: Open a feature request (ready-for-spec)
    Issue->>RA: ready-for-spec starts a run
    RA->>RA: /speckit.specify, then /speckit.clarify
    RA->>Issue: Questions comment (Q1, Q2 + draft spec), label waiting-for-you
    Note over RA: The run ends. Waiting costs no AI credits.
    Issue->>SS: waiting-for-you added
    SS->>Ch: Create or reuse the channel, invite the author and approvers
    SS->>Ch: One header message, one message per question
    SS->>Sync: Switch on
    You->>Ch: Reply in each question's thread
    You->>Ch: Reply "done" or react ✅ on the header
    loop Every 10 minutes while questions are open
        Sync->>Ch: Read the threads and the ✅
    end
    Sync->>Issue: "Answers from Slack" comment, remove waiting-for-you
    Sync->>RA: Restart for #35;12, on behalf of the person who said done
    Sync->>Ch: "Answers are on the issue, agent restarted"
    Sync->>Sync: Switch off when no issue is waiting
    RA->>Issue: Continue from the draft, then plan and tasks, then a spec PR ("Spec for #35;12")
    Issue-->>Ch: Alerts for the spec PR, approval, implementation PR and review
    You->>Issue: Close the issue
    SS->>Ch: Archive the channel
```

</details>

The design rules behind it:

- **The issue stays the source of truth.** Slack is only where people read and
  answer. The agent never talks to Slack; it reads the copied answers like any
  other issue comment, so answering on GitHub still works.
- **The agent never waits.** It stops after asking and is restarted when the
  answers are in. A waiting agent would burn Actions minutes and hit its
  20-minute limit anyway. See [What it costs](#what-it-costs).
- **Only known people count.** Replies and `done` are accepted only from Slack
  users in `SLACK_USER_MAP`. The restart is checked by gh-aw against that
  person's GitHub role, so only people with write access can restart the agent.
- **Slack text is untrusted.** It is copied as quoted text, links are spelled
  out, and `@mentions` are neutralized so they cannot ping anyone on GitHub.

### What you see in Slack

```
#shop-spec-12-promo-codes          purpose: repo: you/shop · issue: #12 · <link>

Spec Bot  Issue #12: Promo codes
          The Research Agent has 2 questions. Reply in the thread under each
          question with a letter or your own words. When you are finished,
          reply `done` in the channel or react ✅ to this message.
          @alice @bob
Spec Bot  Q1. Who can create promo codes?
          • A Admins only (recommended)
          • B Admins and store managers
          └ 2 replies:  alice: "A"   bob: "A, but managers can view them"
Spec Bot  Q2. Can codes be combined?
          └ 1 reply:    alice: "No"
alice     done
Spec Bot  Thanks @alice. Answers are on the issue and the Research Agent has restarted.
Spec Bot  ℹ️ Draft PR opened: #13 spec: promo codes (by spec-bot)
```

If the agent's comment can't be split into questions, the header links to it
and you answer in the header's thread instead.

### One workspace for all your apps

Use **one Slack workspace** for every application made from this template,
with **one Slack app (bot)** installed once. Each application gets a name
prefix (`SLACK_APP_PREFIX`), a home channel and its own spec channels:

```
Slack workspace: your-company
│
├── Slack app "Spec Bot"         installed once → one xoxb- bot token
│
├── shop   (repo you/shop)       SLACK_APP_PREFIX=shop
│   ├── #shop                    home: CI, deploys, digest, alerts with no spec
│   ├── #shop-spec-12-promo-codes      ┐ created per issue when the agent asks,
│   └── #shop-spec-15-guest-checkout   ┘ archived when the issue closes
│
└── billing (repo you/billing)   SLACK_APP_PREFIX=billing
    ├── #billing
    └── #billing-spec-4-invoices
```

- Channel names must be unique across a workspace, which is why the prefix is
  required. Names are lowercase, at most 80 characters, and get `-2`, `-3`, …
  if taken.
- A separate workspace per app is only worth it when an app belongs to a
  client who must not see your other work. For that, Slack Connect (one channel
  shared between workspaces) is usually enough.
- Put each app's channels in their own Slack sidebar section.
- The agents bill the Copilot plan of whoever owns `COPILOT_GITHUB_TOKEN`, so
  every app using your token shares your monthly AI credits. Watch usage with
  `gh aw logs`, or give a busy app its own account's token.

### Setting up the Slack app

Once per Slack workspace:

1. Go to [api.slack.com/apps](https://api.slack.com/apps), choose **Create New
   App → From scratch**, name it (for example "Spec Bot") and pick your
   workspace.
2. Under **OAuth & Permissions → Bot Token Scopes**, add:

   | Scope | Used for |
   |---|---|
   | `chat:write` | Posting alerts, questions and confirmations |
   | `channels:manage` | Creating, describing and archiving spec channels, inviting people |
   | `channels:read` | Checking whether a spec channel still exists |
   | `channels:history` | Reading answers in threads and `done` messages |
   | `reactions:read` | Seeing the ✅ on the questions message |
   | `usergroups:read` (optional) | Inviting everyone in an approver group such as `@shop-team` |
   | `groups:write`, `groups:read`, `groups:history` (only for private spec channels) | The same, for private channels |

3. **Install to Workspace** and copy the **Bot User OAuth Token** (`xoxb-…`).
   It does not expire unless you turn on token rotation.

Per repo (each new app):

| Name | Kind | Value |
|---|---|---|
| `SLACK_BOT_TOKEN` | secret | The same `xoxb-` token for every app |
| `SLACK_HOME_CHANNEL` | variable | ID (`C…`) of the app's home channel. Invite the bot to it once: `/invite @Spec Bot` |
| `SLACK_APP_PREFIX` | variable | Short app name, such as `shop` (defaults to the repo name) |
| `SLACK_USER_MAP` | variable | `{"github-login":"U…","team:core":"S…"}`: who can answer, and who gets mentioned |
| `SLACK_APPROVERS` | variable | Users or groups invited to every spec channel and pinged for approvals |
| `SLACK_SPEC_CHANNEL_PRIVATE` | variable | `true` for private spec channels (needs the `groups:*` scopes) |
| `SLACK_CHANNEL_SPECS`, `SLACK_CHANNEL_PRS`, `SLACK_CHANNEL_CICD`, `SLACK_SPEC_THREADS` | variables | Optional: split messages by topic. See [Channels by topic](#channels-by-topic) |

Slack member and channel IDs are under a profile's or channel's **⋮ → Copy
ID**. Repos under a personal GitHub account need the token set in each repo:

```bash
gh secret set SLACK_BOT_TOKEN --repo you/shop
```

In a GitHub organization, set `SLACK_BOT_TOKEN` and `SLACK_USER_MAP` once as
organization secrets and variables shared with selected repos. A new app then
only needs `SLACK_HOME_CHANNEL` and `SLACK_APP_PREFIX`.

The bot token can post to, create and archive public channels anywhere in the
workspace, and every workflow in a repo that holds it can use it. Share it only
with repos that need it, grant only the scopes above, and keep client-sensitive
apps in private channels or their own workspace.

### Checklist for a new app

1. **Use this template**, then follow Levels 1 to 4.
2. In Slack, create `#<app>` and run `/invite @Spec Bot` in it.
3. Set the variables (and, under a personal account, the token):

   ```bash
   gh variable set SLACK_APP_PREFIX --body "shop"
   ```

   ```bash
   gh variable set SLACK_HOME_CHANNEL --body "C0123HOME"
   ```

   ```bash
   gh variable set SLACK_USER_MAP --body '{"your-github-login":"U0123ABC"}'
   ```

4. Set the agents' Copilot token with `gh secret set COPILOT_GITHUB_TOKEN`.
   The same token works for every app.
5. Dispatch **Project Digest** once. **Expect:** a message in `#<app>`.
6. Open a vague feature request. **Expect:** questions in
   `#<app>-spec-<n>-…` after the Research Agent runs.

### Troubleshooting

| Symptom | Likely cause |
|---|---|
| No spec channel appears | `SLACK_BOT_TOKEN` not set, or the agent's label was added with `GITHUB_TOKEN` (set up the GitHub App, Level 4). Dispatch **Spec Slack channel** with the issue number to post by hand. |
| Answers are not copied | Nobody in `SLACK_USER_MAP` said `done` or reacted ✅, or **Spec Slack answers** is turned off: dispatch it by hand once. |
| The agent did not restart | The person who said done has no write access, or is missing from `SLACK_USER_MAP`. Re-add `ready-for-spec` on the issue. |
| Alerts still go to the home channel | The PR description does not say `Spec for #N` or `Closes #N`. |
| A failure issue labeled `slack` | Read its run log. Repeated failures update nothing until the issue is closed. |

## What it costs

| Meter | Billed by | When |
|---|---|---|
| AI credits | GitHub Copilot (all seven agents), from the token owner's plan. Pro includes 1,500 a month | Only while an agent run is active |
| Actions minutes | GitHub | Every workflow run, each job rounded up to a whole minute. Free on public repos; private repos get a monthly free quota |
| Slack | Slack | Nothing: the Web API is free |

gh-aw caps AI spend in **AI credits (1 credit = $0.01)**:

| Workflow | Per run | Per day, all issues | Time limit |
|---|---|---|---|
| Research | 150 ($1.50) | 400 ($4) | 20 min |
| Dev | 500 ($5) | 800 ($8) | 45 min |
| Review | 50 ($0.50) | 300 ($3) | 15 min |
| UX | 150 ($1.50) | 300 ($3) | 25 min |
| Fix | 150 ($1.50) | 400 ($4) | 30 min |

What runs really cost, from [docs/COSTS.md](docs/COSTS.md):

| Run | Measured cost |
|---|---|
| Research | $0.62 for a very small feature: $0.39 for the agent, $0.23 for the safety scan |
| Dev | $0.24 for a small command-line tool, not known if that includes the safety scan |
| Review | $0.01 |

So plan on roughly **$1 to $1.50 for a small feature**, from issue to reviewed PR.
The safety scan checks what an agent wrote. It runs after every agent except
Review and has its own limit of 400 credits, on top of the table above.

The limits in the first table are ceilings, not prices, sized so a normal month
fits in Copilot Pro's 1,500 credits. When the plan's credits run out, runs fail until the 1st of the
next month unless you set an overage budget in GitHub's billing settings.
Check real usage in the [cost report](docs/COSTS.md#the-cost-report) before you raise the caps.

**Spending less:**

- **Write a clear issue.** Each round of questions is a new run.
- **Skip the agents for small things.** A typo or a one-line fix needs no spec.
- **Lower the caps** (`max-ai-credits`) once you know what your runs use.
- **Try a cheaper model** (`model:`) for one agent at a time and compare. The
  spec is the worst place to save: a weak one costs a second build.

**Pausing, restarting and cost:**

- **Waiting for answers costs no AI.** The agent run has ended; only a label is
  left on the issue.
- **Every restart is a new run.** It starts on a fresh machine and does not
  remember the last one. To limit repeated work, the agent saves its draft spec
  in the questions comment and continues from it, and asks every open question
  in one round.
- **Every clarification round counts against the daily cap.** Three rounds on
  one issue cost about three runs.
- **The answer sync costs nothing while no questions are open.** It switches
  itself off and is switched back on when questions are posted. While on, it
  uses about one Actions minute every 10 minutes.

## Slack notifications

All sources are plain Actions workflows, so no message depends on an agent
choosing to send it. People are @mentioned only when they need to act. With a
bot token, alerts about a spec go to that spec's channel once it exists, and
everything else goes to `SLACK_HOME_CHANNEL`, unless you split them by topic
(below). With only a webhook, everything goes to the webhook's channel.

### Channels by topic

Set any of these repository variables to a channel ID (`C…`) and invite the bot
there. Anything without its own channel still goes to `SLACK_HOME_CHANNEL`,
which stays the general channel.

| Variable | Gets |
|---|---|
| `SLACK_CHANNEL_SPECS` | "Spec ready for review", "Spec approved", the daily spec digest (questions waiting, specs in review, spec PRs from the last 24 hours, task progress), and agent questions if `SLACK_SPEC_THREADS` is `true` |
| `SLACK_CHANNEL_PRS` | PR opened or ready, review requested, review submitted, and a daily list of open PRs and who each is waiting on |
| `SLACK_CHANNEL_CICD` | CI results, deploys, weekly benchmarks |
| `SLACK_HOME_CHANNEL` | The full daily digest, and anything above whose channel is not set |

**Agent questions.** By default each spec gets its own channel
(`#<prefix>-spec-<issue>-<slug>`), created when the agent asks questions and
archived when the issue closes. With `SLACK_SPEC_THREADS=true` and
`SLACK_CHANNEL_SPECS` set, no channels are created: each round of questions is
posted in the specs channel, one message per question with answers in its
thread, and you reply `done` in the thread of the round's first message (or
react ✅ to it).

```bash
gh variable set SLACK_CHANNEL_SPECS --body "C0123SPECS"
gh variable set SLACK_CHANNEL_PRS --body "C0123PRS"
gh variable set SLACK_CHANNEL_CICD --body "C0123CICD"
gh variable set SLACK_SPEC_THREADS --body "true"
```

| When | Message | Mentions |
|---|---|---|
| PR opened or ready for review | PR title and link | `SLACK_REVIEWERS` (not for drafts) |
| Review requested | PR title and link | The requested reviewer |
| Changes requested | Review link | PR author |
| CI finishes | Result, tests, coverage | PR author, on failure |
| `spec-pr-raised` added | Spec ready for review | `SLACK_APPROVERS` |
| `spec-approved` added by a person | Spec approved | Nobody |
| `waiting-for-you` added | The questions, one message each, in the spec's channel (bot token); a "has questions" alert otherwise | Issue author, `SLACK_APPROVERS` |
| Answers copied back | Confirmation in the spec's channel | Whoever said done |
| Issue closed | Spec channel archived | Nobody |
| Deploy, weekly benchmark | Status and numbers | Nobody |
| Weekdays 17:00 UTC | Open PRs (age, CI, waiting on), feature task progress, CI and deploy state; plus a PR digest and a spec digest when their channels are set | Nobody |

A mention falls back to `SLACK_REVIEWERS` when the author is not in the user
map. Labels and PRs created by agents trigger these alerts only after the
GitHub App is set up (Level 4). PRs from forks send nothing, because they
cannot read secrets.

## Status

This is scaffolding: it ships an optional starter app and no credentials. Slack
channels are created by the workflows once you add a bot token. The benchmark step
is a `TODO` placeholder. See
[docs/SETUP.md](docs/SETUP.md).
