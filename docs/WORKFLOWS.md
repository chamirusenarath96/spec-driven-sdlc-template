# Workflows

Everything here runs in GitHub Actions. Seven workflows are **agents**
(`agent-*.md`, compiled to `*.lock.yml`, billed in Copilot AI credits); the rest
are **plain workflows**: scripts with tests, no AI and no credits. The plain ones
move the labels, start the agents and connect Slack; the agents write specs,
designs, code and reviews.

## How the workflows connect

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

## Every workflow

| Workflow | Kind | Starts on | What it does |
|---|---|---|---|
| [`agent-research.md`](../.github/workflows/agent-research.md) | Agent | `roadmap.yml`, for `ready-for-spec` | Writes the spec (and `research.md` for `needs-research`), or asks questions |
| [`agent-ux.md`](../.github/workflows/agent-ux.md) | Agent | `needs-ux` on an issue | Writes `ux.md` and mockups, or `DESIGN.md` for a design guideline issue |
| [`agent-dev.md`](../.github/workflows/agent-dev.md) | Agent | `roadmap.yml`, for an approved spec | Builds the spec with tests, opens the build PR |
| [`agent-review.md`](../.github/workflows/agent-review.md) | Agent | A `feat:` or `agent-generated` PR opened or updated | Reviews the PR against the spec. Comments only |
| [`agent-security.md`](../.github/workflows/agent-security.md) | Agent | A PR opened or updated (it waits for that commit's **Security scan**); the weekly scan of `main`. Off until `SECURITY_AGENT` is `on` | Reviews the PR's security in one comment; triages open alerts into the Security tab |
| [`agent-fix.md`](../.github/workflows/agent-fix.md) | Agent | `/fix` on a PR; `auto-fix.yml` | Fixes review comments or a failed check, in one commit |
| [`agent-ui.md`](../.github/workflows/agent-ui.md) | Agent | `/ui <command>` on a PR | One impeccable design command on the PR's UI files |
| [`issue-fields.yml`](../.github/workflows/issue-fields.yml) | Plain | An issue opened | Turns the Feature request answers into routing labels |
| [`roadmap.yml`](../.github/workflows/roadmap.yml) | Plain | Labels, PRs, agent runs, daily | Keeps every item's status right and starts the Research and Dev Agents |
| [`agent-ux-trigger.yml`](../.github/workflows/agent-ux-trigger.yml) | Plain | A spec PR merged | Adds `needs-ux` when the spec needs a UI |
| [`plan-issues.yml`](../.github/workflows/plan-issues.yml) | Plain | A PR that changes `docs/plans/`; its merge | Checks a plan, then creates its issues |
| [`spec-slack.yml`](../.github/workflows/spec-slack.yml), [`spec-slack-sync.yml`](../.github/workflows/spec-slack-sync.yml) | Plain | `waiting-for-you`; every 10 minutes | A Slack channel per spec; copies answers back and restarts the Research Agent |
| [`auto-fix.yml`](../.github/workflows/auto-fix.yml) | Plain | CI or the Fix Agent finished | Starts the Fix Agent for a failed `test` check, if turned on |
| [`ci.yml`](../.github/workflows/ci.yml) | Plain | Every PR, pushes to `main` | Lint, types, tests, build, browser tests and pictures, `bug-proof` |
| [`security.yml`](../.github/workflows/security.yml) | Plain | Every PR, pushes to `main`, weekly | Trivy, Gitleaks and Semgrep to the Security tab |
| [`ai-review.yml`](../.github/workflows/ai-review.yml) | Plain (outside LLM) | PRs, `/review` | Free Groq-based review comments, if `GROQ_API_KEY` is set |
| [`gh-aw-compile.yml`](../.github/workflows/gh-aw-compile.yml) | Plain | PRs that change workflows | Fails if a `.lock.yml` is stale |
| [`scripts-test.yml`](../.github/workflows/scripts-test.yml) | Plain | PRs that change scripts, workflows, personas | Runs every script test |
| [`skills-vet.yml`](../.github/workflows/skills-vet.yml), [`skills-update.yml`](../.github/workflows/skills-update.yml) | Plain | Lock file changes; weekly | Vets the pinned skills; opens a PR when one changed upstream |
| [`production-errors.yml`](../.github/workflows/production-errors.yml) | Plain | Every 6 hours | One issue per error of the live app, from Sentry (optional) |
| [`cost-report.yml`](../.github/workflows/cost-report.yml) | Plain | An agent run finished; monthly | The cost of each run on its item, and a monthly report |
| [`agent-notify.yml`](../.github/workflows/agent-notify.yml) | Plain | PRs, reviews, labels | Slack alerts, mentioning people only when they must act |
| [`project-digest.yml`](../.github/workflows/project-digest.yml) | Plain | Weekdays | A Slack digest of what waits on whom |
| [`deploy.yml`](../.github/workflows/deploy.yml) | Plain | Vercel deployment events | Reports what was deployed |
| [`perf.yml`](../.github/workflows/perf.yml) | Plain | Weekly, pushes to `src/` | A place for your own benchmark |
| [`pr-pictures-cleanup.yml`](../.github/workflows/pr-pictures-cleanup.yml) | Plain | Daily | Removes pictures of closed PRs |
| [`setup-labels.yml`](../.github/workflows/setup-labels.yml) | Plain | By hand, once | Creates the labels |
| [`dependabot.yml`](../.github/dependabot.yml) | Dependabot | Weekly | Update PRs for Actions and npm packages |

A plain workflow that can fail in a way a person must act on files one labelled
issue (P1, P2 or P3): [`gha-ci-failure-triage`](../.claude/skills/gha-ci-failure-triage/SKILL.md).

## Agentic workflows (`gh-aw`)

The `.github/workflows/agent-*.md` files are written in [GitHub Agentic Workflows](https://github.github.com/gh-aw/)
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
| `agent-research.md` | `roadmap.yml`, for `ready-for-spec` issues | admin, maintainer, write | Copilot (`sonnet`) | 150 / 400 |
| `agent-dev.md` | `roadmap.yml`, for approved specs | admin, maintainer | Copilot (`sonnet`) | 500 / 800 |
| `agent-review.md` | `feat:` / `agent-generated` PR opened or updated | admin, maintainer, write | Copilot (`gpt-5`) | 50 / 300 |
| `agent-ux.md` | `needs-ux` label (added by `agent-ux-trigger.yml` when a spec that needs UI merges) | admin, maintainer, write | Copilot (`sonnet`) | 150 / 300 |
| `agent-fix.md` | `/fix` comment on a PR (or inline review comment); `auto-fix.yml`, if turned on | admin, maintainer | Copilot (`sonnet`) | 150 / 400 |
| `agent-ui.md` | `/ui <command>` comment on a PR | admin, maintainer | Copilot (`sonnet`) | 150 / 300 |
| `agent-security.md` | With the variable `SECURITY_AGENT` set to `on`: a PR opened or updated (a step waits up to 10 minutes for that commit's **Security scan**) and the weekly scan of `main`. Always by hand with a PR number | admin, maintainer, write | Copilot (`gpt-5`) | 100 / 300 |

The UX, Dev, Review, Fix, UI and Security workflows first install the skills pinned in
`.claude/skills.lock.json` (a pre-agent step, outside the firewall) and stop
if any fails its hash or vetting check. Related plain workflows:
`agent-ux-trigger.yml` (adds `needs-ux` after a spec merge; needs
`AGENT_TRIGGER_TOKEN`), `skills-vet.yml` (gate on lock changes) and
`skills-update.yml` (weekly pin-bump PR).

`roadmap.yml` dispatches the Research and Dev workflows with `item_number`, on
behalf of the person who decided (see [Roadmap](#roadmap-plain-github-actions)).
You can dispatch them yourself too, which skips the queue. `needs-ux` is removed
when the UX run starts; add it again to re-run.

### Safe outputs

| Workflow | May request | Limits |
|---|---|---|
| Research | draft PR, 1 comment, label | `specs/**` only |
| Dev | draft PR, 1 comment, label | `src/**`, `tests/**`, `specs/**` (adjust to your layout) |
| Review | up to 10 inline comments, 1 review | `COMMENT` only |
| Security | 1 PR comment (older ones hidden), up to 10 code-scanning alerts, up to 5 alert fix suggestions | No issues, no pushes, never dismisses an alert |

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
--here` (a one-time local step, see [SETUP.md](SETUP.md)) writes the step
files into `.claude/skills/speckit-*/SKILL.md` (Spec Kit 1.x; older releases
used `.claude/commands/speckit.*.md`), and those get committed to the repo like
any other file. The agents open and follow them in the runner. If they are
missing (Spec Kit was never installed), the agents stop rather than improvise the spec
structure by hand — that's deliberate, not a bug to work around by re-adding
freeform templates.

### Engine and models

All seven agents use gh-aw's `copilot` engine with one secret,
`COPILOT_GITHUB_TOKEN`. Research, UX, Dev, Fix and UI use `sonnet`; Review and Security use `gpt-5`, a
different model family, so it does not share the author's blind spots. Spec
Kit steps are prompt files under `.claude/skills/speckit-*/` (or
`.claude/commands/` on older Spec Kit), which the agents open and follow, so
they work on any engine.

- **Change a model:** edit `model:` under `engine:` in the `agent-*.md` file and
  run `gh aw compile`. A model your Copilot plan does not offer fails the run
  with a "model not supported" error. gh-aw recommends the `sonnet` and `opus`
  aliases.
- **Use your own Anthropic key instead:** replace the `engine:` block with
  `engine: claude`, set `ANTHROPIC_API_KEY`, recompile and commit. Billing then
  goes to Anthropic. A Claude subscription token (`CLAUDE_CODE_OAUTH_TOKEN`)
  does not work with gh-aw.
- **An AI gateway:** gh-aw can point an engine at another endpoint through
  `engine.env` (`ANTHROPIC_BASE_URL` for Claude, `COPILOT_PROVIDER_BASE_URL`
  for bring-your-own-key) plus the domain in `network.allowed`. This still
  needs the gateway's key and is not set up here.

### Budget controls

`max-ai-credits`, `max-daily-ai-credits` and `timeout-minutes` are set in each
workflow. Raise them only after checking real usage with `gh aw logs`.

### What it costs

Each agent run is billed in GitHub Copilot AI credits (1 credit = $0.01) to
the owner of `COPILOT_GITHUB_TOKEN`, capped per run and per day by the numbers in
the table above. A clarification round ends the run, and waiting costs no AI.
Every restart, whether from Slack or by re-adding `ready-for-spec`, is a new run
that starts from scratch and counts against the daily cap. The agent keeps its
draft spec in the questions comment so the next run can continue from it. See
the README, [What it costs](../README.md#what-it-costs), and measured costs
per run in [COSTS.md](COSTS.md).

## Spec Slack channels (plain GitHub Actions)

| Workflow | Trigger | Does | Permissions |
|---|---|---|---|
| `spec-slack.yml` | `waiting-for-you` added; `ready-for-spec` added again; issue closed; manual with `issue` | Creates or reuses `#<prefix>-spec-<issue>-<slug>`, posts one message per question, switches the sync on; stops waiting if answered on GitHub; archives on close | `issues: write`, `actions: write` |
| `spec-slack-sync.yml` | Every 10 minutes while switched on; manual | When someone in `SLACK_USER_MAP` says `done` or reacts ✅, copies the answers to the issue, removes `waiting-for-you` and dispatches the Research Agent; switches itself off when nothing is waiting | `issues: write`, `actions: write` |

Both call `.github/scripts/spec-slack.sh`; its pure parts are tested by
`test-spec-slack.sh` and the whole round trip by `test-spec-slack-flow.sh`
(fake Slack and `gh`). State lives in one hidden comment per issue. The
Research Agent is restarted with `workflow_dispatch`, and gh-aw checks the
repository role of the person who said done (`aw_context.actor`), not the
bot's. Failures file one `slack` issue (P2), however often the job fails.

## Labels from the issue form (plain GitHub Actions)

| Workflow | Trigger | Does | Permissions |
|---|---|---|---|
| `issue-fields.yml` | An issue opened; manual with `issue` | Reads the answers of the Feature request form and adds `needs-design`, `needs-research`, `security-review`, `for-a-person` and the priority | `issues: write` |

It calls `.github/scripts/issue-fields.sh`, tested by `test-issue-fields.sh`. It
only adds labels that are missing, and runs once, so a label you remove stays
removed. The priority counts only when the author has write access. A failure
files one `issue-fields` issue (P3). What each label does: [LABELS.md](LABELS.md#1b-labels-from-the-feature-request-form).

## Roadmap (plain GitHub Actions)

| Workflow | Trigger | Does | Permissions |
|---|---|---|---|
| `roadmap.yml` | A roadmap label added; `waiting-for-you` removed; issue closed or reopened; PR opened, edited or closed; a Research, Dev or UX run finished; daily; manual | Corrects the status label of every item, writes questions, closes live and dropped items, then starts the Research or Dev Agent for the next item of each stream | `issues: write`, `actions: write` |

It calls `.github/scripts/roadmap.sh`, tested by `test-roadmap.sh` (fake `gh`).
Every run looks at all items, so a missed event is repaired by the next one. It
always checks out the default branch, so a PR cannot change the script that
receives the token, and ignores fork PRs and Dependabot PRs. It checks the role of the person who
added the label or merged the spec, and starts the agent with
`workflow_dispatch` on their behalf; gh-aw checks the role again. Failures file
one `roadmap` issue (P2), and nothing starts while an item can't be read.
Rules: [ROADMAP.md](ROADMAP.md).

## Errors of the live app (plain GitHub Actions)

| Workflow | Trigger | Does | Permissions |
|---|---|---|---|
| `production-errors.yml` | Every 6 hours; manual | Keeps one issue per error of the live app, read from Sentry. Off until you set it up | `issues: write` |

It calls `.github/scripts/production-errors.sh`, tested by `test-production-errors.sh`.
Nothing Sentry sends is copied as it is: the kind of error, numbers and dates must have a
fixed form, and the route must be a folder of the app. At most 5 new issues per run. A
failure files one `error-sync` issue (P2). Guide:
[SETUP.md](SETUP.md#errors-of-the-live-app-sentry-optional).

## Issues from a plan (plain GitHub Actions)

| Workflow | Trigger | Does | Permissions |
|---|---|---|---|
| `plan-issues.yml` | A PR that changes `docs/plans/`; its merge; manual with `plan` | Checks the plan on the PR. After the merge, creates one `idea` per new item and lists them on the PR | `issues` and `pull-requests: write`, only after the merge |

It calls `.github/scripts/plan-issues.py`, tested by `test-plan-issues.py`. It never
changes an existing issue, and a second run creates only what is missing. A failure
files one `plan-issues` issue (P2). Guide: [plans/README.md](plans/README.md).

## Automatic fixes (plain GitHub Actions)

| Workflow | Trigger | Does | Permissions |
|---|---|---|---|
| `auto-fix.yml` | `CI` or the Fix Agent finished, if `AUTO_FIX_ATTEMPTS` is set | Starts the Fix Agent for a failed `test` check, or asks a person | `actions`, `issues`, `pull-requests` and `statuses: write` |

It calls `.github/scripts/auto-fix.sh`, tested by `test-auto-fix.sh`. The number of
attempts is kept in one comment on the pull request. If that comment can't be read,
nothing starts. A failure files one `auto-fix` issue (P2). Guide:
[AGENTS.md](AGENTS.md#automatic-fixes).

## Cost report (plain GitHub Actions)

| Workflow | Trigger | Does | Permissions |
|---|---|---|---|
| `cost-report.yml` | An agent run finished; the 1st of each month; manual with `month` | Writes the cost of each run in one comment on its item, and last month's costs and progress in one issue and Slack | `issues: write`, read for runs and pull requests |

It calls `.github/scripts/costs.sh`, tested by `test-costs.sh` (shortened logs of
real runs and a fake `gh`). It reads only the values gh-aw itself logs in the first
and last job of a run, never the agent's text. The test fails if a gh-aw update
renames them. In a public repo it posts only with `COST_REPORT=on`. A failure files
one `cost-report` issue (P3) and stops no agent. Guide: [COSTS.md](COSTS.md).

## Dependency updates (Dependabot)

Once a week, [`dependabot.yml`](../.github/dependabot.yml) opens `chore:` PRs for
outdated GitHub Actions and npm packages: one for all small updates of each kind,
and one per major update. New versions wait 7 days, security fixes don't. It uses
no AI credits, starts no agent and never changes a roadmap item.

**What to do with an update PR:**

- **Checks pass, small update:** look through the release notes and merge it.
- **Major update:** read what breaks first. If your code must change, open an issue.
- **Checks fail:** leave it open while you fix the cause, or close it. Dependabot
  then skips that version.
- **"changes compiled files":** close it. Change the `agent-*.md` file or the gh-aw
  version and run `gh aw compile`.

When you add a folder with its own `package.json`, or a composite action, list it
in `dependabot.yml`. `test-dependabot.sh` fails until you do.

Dependabot's PRs can't read your Actions secrets, so they send no Slack messages.
The design skills have their own update workflow, `skills-update.yml`.

## CI / Deploy / Perf / Digest / Agent-Notify (plain GitHub Actions)

`ci.yml`, `pr-pictures-cleanup.yml`, `deploy.yml`, `perf.yml`, `project-digest.yml`, and
`agent-notify.yml` are ordinary GitHub Actions — no agent involvement, no
compile step.

- **`ci.yml`** finds the app (the repo root, else `starters/nextjs`) and runs its
  lint, types, tests and build with a read-only token: [TESTING.md](TESTING.md).
  On a pull request, the job `browser` also tries the app in Chromium, and the job
  `pictures` shows the result in one comment. Only `pictures` can write. It runs
  `.github/scripts/pr-pictures.sh` from the default branch, never code of the pull
  request, and is tested by `test-pr-pictures.sh`. The job `bug-proof` runs the tests
  of a bug fix on the old code, with a token that can only read:
  `.github/scripts/bug-path.sh`, tested by `test-bug-path.sh`.
- **`pr-pictures-cleanup.yml`** removes the pictures of closed pull requests every
  day from the branch `pr-pictures`. Never merge or protect that branch.
- **`deploy.yml`** reports what Vercel deployed to production. Previews show up on
  the pull request itself. Setup: [SETUP.md](SETUP.md), step 2.
- **`perf.yml`** has a `TODO` step for your own benchmark.
- `project-digest.yml` and `agent-notify.yml` need no changes.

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
  The optional `SLACK_CHANNEL_SPECS`, `SLACK_CHANNEL_PRS` and
  `SLACK_CHANNEL_CICD` override this per topic (README, "Channels by topic").

### Why agent milestones aren't emitted by the agent

A message sent by an agent depends on its run reaching that step and reporting
accurately. `agent-notify.yml` reads real GitHub events instead, so it works the
same for humans and agents.

## Required secrets

| Secret | Used by | Purpose |
|---|---|---|
| `COPILOT_GITHUB_TOKEN` | Every agent | Copilot engine and threat detection. Fine-grained token with "Copilot Requests: Read"; its owner's plan pays |
| `ANTHROPIC_API_KEY` | Optional | Only if you switch an agent to `engine: claude` |
| `AGENT_APP_PRIVATE_KEY` (+ variable `AGENT_APP_CLIENT_ID`) | Research, Dev | Opens PRs that trigger CI, once not staged |
| `SLACK_BOT_TOKEN` (+ variables `SLACK_HOME_CHANNEL`, `SLACK_APP_PREFIX`, `SLACK_USER_MAP`) | every Slack caller, `spec-slack.yml`, `spec-slack-sync.yml` | Posts to the home channel and runs the channel per spec. Preferred over the webhook when both are set |
| `SLACK_WEBHOOK_URL` | `ci.yml`, `deploy.yml`, `perf.yml`, `project-digest.yml`, `agent-notify.yml` | Posts to one Slack channel when there is no bot token. With neither, notifications are skipped with a notice |
| `GITHUB_TOKEN` (default) | all workflows | Standard Actions token; `gh-aw` safe-outputs and `project-digest.yml`'s `gh` calls use this |

See [`.env.example`](../.env.example) for the same list with local-dev
notes, and [SETUP.md](SETUP.md) for how to actually set each one.
