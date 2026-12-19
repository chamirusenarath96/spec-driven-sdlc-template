# Labels: what each one means and what to do next

Labels carry all the state in this template. An issue's labels tell you which
stage it is in, who is waiting on whom, and what you do next. There is no
source of truth. Agents do not move Project board items: use the Project's
built-in workflows or move them by hand (see [PROJECT_SETUP.md](PROJECT_SETUP.md)).

Labels are not copied when you create a repo from the template. Run the
**Setup labels** workflow once (Actions tab, or `gh workflow run setup-labels.yml`).
It creates every label below with its description, and it is safe to re-run.

There are two kinds:

- **Pipeline labels** move a feature from idea to merged code. Two of them are
  **commands**: adding them starts an agent.
- **Triage labels** are put on issues that workflows file when they fail.

## Pipeline at a glance

```mermaid
flowchart LR
    A["Issue opened<br/><b>needs-spec</b>"] --> B{"Research Agent"}
    B -->|questions| C["<b>needs-clarification</b>"]
    C -->|"answers + needs-spec again<br/>(or done in Slack)"| B
    B -->|spec ready| D["<b>spec-in-review</b><br/>spec PR labeled <b>spec</b>"]
    D -->|"UI changes: merge spec PR,<br/><b>needs-ux</b> added for you"| U{"UX Agent"}
    U -->|design ready| V["<b>ux-in-review</b><br/>PR labeled <b>ux</b>"]
    V -->|"merge UX PR,<br/>add <b>spec-approved</b>"| E
    D -->|"no UI: merge spec PR,<br/>add <b>spec-approved</b>"| E{"Dev Agent"}
    E -->|another issue open| F["<b>blocked</b>"]
    F -->|"blocker closed,<br/>add spec-approved again"| E
    E -->|code ready| G["<b>in-review</b><br/>PR labeled <b>agent-generated</b>"]
    G -->|"comment /fix"| X{"Fix Agent"}
    X -->|commit on the PR| G
    G -->|"review and merge"| H["Done<br/>(issue closes)"]
```

## Stage by stage

Each stage below says what the label means, who sets it, and exactly what to
do next. "You" means a person with write access (maintainer or admin for
`spec-approved`).

### 1. `needs-spec`: ask for a spec

| | |
|---|---|
| Means | Command: the Research Agent should turn this issue into a spec |
| Set by | You. The **Feature request** issue template adds it automatically |
| Starts | `agent-research.md` (Research Agent). The label is **removed when the run starts** |
| Slack | Nothing yet. If the issue had open questions, adding it again stops the spec channel waiting |

**What to do:** write a concrete issue: what is needed, for whom, and why.
Then wait. Within a few minutes, look at the run in the Actions tab.

- The label disappeared and the issue got a comment: the agent ran. Go to
  stage 2 or 3 depending on the comment.
- The label disappeared and nothing happened: the run is in **preview mode**
  (`staged: true`, Level 3). Its intended outputs are in the run summary.
- The label stayed: the workflow did not start. Check that you have write
  access, that `COPILOT_GITHUB_TOKEN` is set, and that the lock file is compiled
  (`gh aw compile`).

**To re-run** at any time, add `needs-spec` again. Each run is billed
separately (see the README, [What it costs](../README.md#what-it-costs)).

### 2. `needs-clarification`: the agent has questions

| | |
|---|---|
| Means | The spec cannot be written until a person answers some questions |
| Set by | Research Agent, with a "Questions from the Research Agent" comment |
| Starts | `spec-slack.yml` (a Slack channel per spec, with a bot token) and an alert in `agent-notify.yml` |
| Removed by | The answer sync, or adding `needs-spec` again |

**What to do:** answer every question. Pick one of the two ways:

- **In Slack (Level 5):** open the `#<prefix>-spec-<issue>-<slug>` channel,
  reply in each question's thread, then post `done` or react ✅. Within about
  10 minutes the answers are copied to the issue, this label is removed and
  the Research Agent restarts by itself. Only people in `SLACK_USER_MAP` with
  write access can do this.
- **On GitHub:** reply to the questions comment on the issue, then add
  `needs-spec` again. That removes this label and restarts the agent.

The agent saves its draft in the questions comment, so the next run continues
from it rather than starting again.

### 3. `spec-in-review` (issue) and `spec` (PR): review the spec

| | |
|---|---|
| Means | A draft PR titled `spec: …` holds `specs/NNN-slug/` (spec, plan, tasks) |
| Set by | Research Agent: `spec-in-review` on the issue, `spec` on the PR |
| Starts | `agent-notify.yml` alerts when the PR opens. CodeRabbit and the AI review skip `spec:` PRs |

**What to do:** read `spec.md` (what and why), `plan.md` (how) and `tasks.md`
(the steps). Then either:

- **Change it:** comment on the PR and push edits yourself, or answer on the
  issue and add `needs-spec` again for a fresh draft.
- **Accept it:** mark the PR ready, approve it and **merge it**. The Dev Agent
  only implements a spec that is on the default branch.

You can remove `spec-in-review` once the spec PR is merged.

If the issue also has **`ux-required`**, the spec's UI/UX section says the
feature changes the interface. Go to step 3a next, not step 4.

### 3a. `needs-ux`, `ux-in-review` (issue) and `ux` (PR): design the front end

| | |
|---|---|
| Means | `ux-required`: the spec has UI changes. `needs-ux`: command, start the UX Agent. `ux-in-review`: a draft `ux: …` PR holds `ux.md` and HTML mockups |
| Set by | Research Agent (`ux-required`), **Start UX Agent** (`needs-ux`, when the spec PR merges, if `AGENT_TRIGGER_TOKEN` is set) or you, UX Agent (`ux-in-review` on the issue, `ux` on the PR) |
| Starts | `agent-ux.md` (UX Agent). `needs-ux` is **removed when the run starts** |
| Slack | "UX Agent started", then "UX design ready for review", in the specs channel |

**What to do:** merge the spec PR. `needs-ux` is added for you; if the
`AGENT_TRIGGER_TOKEN` secret isn't set, a comment and a Slack message ask you
to add it. The repo needs a `DESIGN.md` first (see "`design-system`" below).
For changes to existing screens the agent audits and critiques the current UI
before redesigning it; the findings are in `ux.md`. When the `ux:` PR
appears, open the mockups (download the HTML files, or view them in the PR's
file view) and read `ux.md`: flows, states, copy and accessibility. Change it
by commenting or pushing edits, or merge it. If the agent asked questions
instead ("### Questions from the UX Agent"), answer on the issue and add
`needs-ux` again. Then add `spec-approved`. The Dev Agent refuses to build a
`ux-required` feature until `ux.md` is merged.

### `design-system`: choose the design guideline (once per repo)

| | |
|---|---|
| Means | The issue holds the answers to "which design guideline do we follow" |
| Set by | **Setup labels** (opens the issue when there is no `DESIGN.md`) or the **Design guideline** issue form |
| Starts | Nothing by itself. Add `needs-ux` and the UX Agent writes `DESIGN.md` and `PRODUCT.md` as a `ux:` PR |

**What to do:** answer the questions, add `needs-ux`, review and merge the PR.
Every UI the agents build after that uses shadcn/ui components styled by
`DESIGN.md`.

### 4. `spec-approved`: build it

| | |
|---|---|
| Means | Command: the Dev Agent should implement the merged spec |
| Set by | You (maintainer or admin), **after** the spec PR is merged |
| Starts | `agent-dev.md` (Dev Agent), straight away. The label is **removed when the run starts** |
| Slack | "Dev Agent started", with a link to the run |

**What to do:** add the label only once the spec PR is merged. The Dev Agent
opens a draft PR; reviewing and merging it is up to you.

If the agent stops with a comment instead of a PR, read it. The usual causes
are that the spec PR is not merged yet (merge it and add `spec-approved`
again), or `/speckit.analyze` found a gap in the spec (fix the spec in a
PR, then add `spec-approved` again).

### 5. `blocked`: waiting on another issue

| | |
|---|---|
| Means | This issue depends on another issue that is still open |
| Set by | Dev Agent, with a comment naming the other issue |

**What to do:** finish or close the blocking issue first. Then remove
`blocked` and add `spec-approved` again.

### 6. `in-review` (issue) and `agent-generated` (PR): review the code

| | |
|---|---|
| Means | A draft PR titled `feat: …` implements the spec and says `Closes #<issue>` |
| Set by | Dev Agent: `in-review` on the issue, `agent-generated` on the PR |
| Starts | CI, the Review Agent (comments against the spec's acceptance criteria), the security scan, and once the PR is marked ready, CodeRabbit and the AI review |

**What to do:** mark the PR **ready for review**, read the review comments
and the Security tab. To have the comments addressed, comment **`/fix`**
(optionally `/fix <what to focus on>`): the Fix Agent pushes a commit to the
PR, replies on each comment and posts a summary. To refine the UI, comment
**`/ui <command>`** (`/ui audit`, `/ui polish`, `/ui harden`, ...): the UI
Agent runs that impeccable command on the PR's UI files. Or push changes yourself.
Comment `/review` to run the AI review again after changes. Approve and merge: this is always a person's
decision. Merging closes the issue, and `deploy.yml` runs.

## Triage labels: when a workflow fails

Workflows that fail in a way someone must act on file an issue through
[`.github/actions/file-ci-failure-issue`](../.github/actions/file-ci-failure-issue/action.yml).
The rule behind it is in
[`.claude/skills/gha-ci-failure-triage`](../.claude/skills/gha-ci-failure-triage/SKILL.md).
Each issue gets `bug`, one priority and one component.

| Label | Means | What to do |
|---|---|---|
| `bug` | Something is broken. On every failure issue | Open the run linked in the issue and read the failing step |
| `P1` + `urgent` | Production is affected: a deploy or migration failed | Act now: roll back or fix forward, then close the issue |
| `P2` | Merging or integration is blocked: CI, the security scan on `main`, Slack sync | Fix within the day. Keep the issue open until a run passes |
| `P3` | Advisory: AI review, benchmarks, warmups | Fix when convenient |

| Component | Filed by | Usual fix |
|---|---|---|
| `ci` | `ci.yml` | Run the tests locally and fix the failure |
| `deploy` | `deploy.yml` (when you wire it up) | See the deploy log, then roll back or redeploy |
| `slack` | `spec-slack.yml`, `spec-slack-sync.yml` | Check `SLACK_BOT_TOKEN`, that the bot is in the channel and its scopes. See the README's [Troubleshooting](../README.md#troubleshooting) |
| `security` | `security.yml`, on `main` or the weekly run | Open **Security → Code scanning**. Upgrade the dependency, or rotate a leaked secret *and* remove it from history |
| `ai-review` | `ai-review.yml` | Check `GROQ_API_KEY`, the Groq quota and `AI_REVIEW_MODEL` |

Scheduled and repeating jobs reuse one open issue instead of filing one per
run. Close the issue when the job passes again.

## Who may add which label

| Label | Who | Why |
|---|---|---|
| `needs-spec` | write, maintainer, admin | Starts a paid agent run |
| `needs-ux` | write, maintainer, admin | Starts a paid agent run (design files only) |
| `spec-approved` | maintainer, admin | Starts an agent that writes code (its PR still needs your merge) |
| `/fix` comment | maintainer, admin | Starts an agent that pushes to the PR branch |
| `/ui` comment | maintainer, admin | Starts an agent that may push UI changes to the PR branch |
| Everything else | Agents and workflows | Shows state. You may remove these by hand to tidy up |

A label added by another workflow with the default `GITHUB_TOKEN` does not
start other workflows. That is why the agents need the GitHub App (Level 4)
before their labels can start the Slack and alert workflows.
