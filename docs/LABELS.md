# Labels: what each one means and what to do next

Labels carry all the state in this template. An issue's labels tell you which
stage it is in, who is waiting on whom, and what you do next. The rules for the
roadmap (order, streams, what starts when) are in [ROADMAP.md](ROADMAP.md).

Labels are not copied when you create a repo from the template. Run the
**Setup labels** workflow once (Actions tab, or `gh workflow run setup-labels.yml`).
It creates every label below with its description, and it is safe to re-run.

There are two kinds:

- **Pipeline labels** move a feature from idea to merged code. You set two of
  them, `ready-for-spec` and `spec-approved`; `roadmap.yml` moves the rest.
- **Triage labels** are put on issues that workflows file when they fail.

## Pipeline at a glance

```mermaid
flowchart LR
    I["Issue opened<br/><b>idea</b>"] -->|"you add"| A["<b>ready-for-spec</b>"]
    A --> B{"Research Agent<br/><b>spec-being-written</b>"}
    B -->|questions| C["<b>waiting-for-you</b>"]
    C -->|"answers + ready-for-spec again<br/>(or done in Slack)"| B
    B -->|spec ready| D["<b>spec-pr-raised</b><br/>spec PR labeled <b>spec</b>"]
    D -->|"you merge it, or add<br/>the label"| S["<b>spec-approved</b>"]
    S -->|"UI changes:<br/><b>needs-ux</b> added for you"| U{"UX Agent"}
    U -->|design ready| V["<b>ux-in-review</b><br/>PR labeled <b>ux</b>"]
    V -->|"you merge it"| E
    S -->|"no UI"| E{"Dev Agent<br/><b>being-built</b>"}
    E -->|"blocked or gap"| F["<b>on-hold</b>"]
    F -->|"solved,<br/>add spec-approved again"| E
    E -->|code ready| G["<b>build-pr-raised</b><br/>PR labeled <b>agent-generated</b>"]
    G -->|"comment /fix"| X{"Fix Agent"}
    X -->|commit on the PR| G
    G -->|"you review and merge"| H["<b>live</b><br/>(issue closes)"]
```

## Stage by stage

Each stage below says what the label means, who sets it, and exactly what to
do next. "You" means a person with write access (maintainer or admin for
`spec-approved`).

### 1. `idea`, then `ready-for-spec`: ask for a spec

| | |
|---|---|
| Means | `idea`: not decided yet. `ready-for-spec`: the Research Agent should write the spec |
| Set by | `idea`: the **Feature request** form. `ready-for-spec`: only you |
| Starts | `agent-research.md` (Research Agent), through `roadmap.yml`, when the stream has no other spec in progress. The label becomes `spec-being-written` |
| Slack | Nothing yet. If the issue had open questions, adding it again stops the spec channel waiting |

**What to do:** write a concrete issue: what is needed, for whom, and why. Add
`ready-for-spec` and wait a few minutes.

- `spec-being-written` and a comment on the issue: the agent ran. Go to stage 2
  or 3 depending on the comment.
- `spec-being-written` and nothing else: the run is still busy, or in **preview
  mode** (`staged: true`, Level 3). Its intended outputs are in the run summary.
- `ready-for-spec` stays: another spec of the stream is in progress, or see
  [When something looks wrong](ROADMAP.md#when-something-looks-wrong).

**To re-run** at any time, add `ready-for-spec` again. Each run is billed
separately (see the README, [What it costs](../README.md#what-it-costs)).

### 1a. `needs-design`: choose a design first (optional)

| | |
|---|---|
| Means | The spec waits until you have chosen a design |
| Set by | You, the Feature request form, or the designer when you ask it for designs in a Claude Code session |
| Starts | Nothing. It holds `ready-for-spec` back |
| Removed by | `roadmap.yml`, when a maintainer or admin merges the design PR with its decision page, or you, to go on without a design |

**What to do:** ask for designs ("Use the designer agent for #12"), say which one you
want, and merge its PR. Details: [design/README.md](design/README.md).

### 1b. Labels from the Feature request form

The form asks four questions, and `issue-fields.yml` turns the answers into
labels when the issue is opened. None of them starts an agent; each one only
holds the item back or asks for more care. You can add or remove them by hand at
any time.

| Label | Form answer | Effect |
|---|---|---|
| `needs-design` | "Show me designs to choose from before the spec" | Stage 1a. The roadmap writes on the issue how to ask the designer |
| `needs-research` | "Research first?": yes | The Research Agent first writes `research.md` in the spec folder: options, sources, one recommendation. You accept it by merging the spec PR |
| `security-review` | "Does it touch security?": yes | The spec gets a security checklist (OWASP ASVS) and security acceptance criteria; the Dev Agent tests each one, and the Security Agent looks closely at the build PR |
| `for-a-person` | "Who does it?": a person | No agent starts for the item, whatever its status. The roadmap says so if someone adds `ready-for-spec` or `spec-approved`. Remove the label to hand it to the agents |
| `priority: …` | "Priority" | Only counted when the author has write access or more |

### 2. `waiting-for-you`: a question needs your answer

| | |
|---|---|
| Means | Nothing continues for this item until a person answers |
| Set by | Research Agent, with a "Questions from the Research Agent" comment, or `roadmap.yml`, with a comment and the **Question for you** line in the issue. You can add it yourself to stop an item |
| Starts | For the Research Agent's questions: `spec-slack.yml` (a Slack channel per spec, with a bot token) and an alert in `agent-notify.yml` |
| Removed by | You, the Slack answer sync, or adding `ready-for-spec` or `spec-approved` again |

**What to do:** for the Research Agent's questions, pick one of the two ways:

- **In Slack (Level 5):** open the `#<prefix>-spec-<issue>-<slug>` channel,
  reply in each question's thread, then post `done` or react ✅. Within about
  10 minutes the answers are copied to the issue, this label is removed and
  the Research Agent restarts by itself. Only people in `SLACK_USER_MAP` with
  write access can do this.
- **On GitHub:** reply to the questions comment on the issue, then add
  `ready-for-spec` again. That removes this label and restarts the agent.

The agent saves its draft in the questions comment, so the next run continues
from it rather than starting again. For any other question, do what the
**Question for you** line says.

### 3. `spec-pr-raised` (issue) and `spec` (PR): review the spec

| | |
|---|---|
| Means | A draft PR titled `spec: …` holds `specs/NNN-slug/` (spec, plan, tasks) |
| Set by | Research Agent and `roadmap.yml`: `spec-pr-raised` on the issue, `spec` on the PR |
| Starts | `agent-notify.yml` alerts when the PR opens. CodeRabbit and the AI review skip `spec:` PRs |

**What to do:** read `spec.md` (what and why), `plan.md` (how) and `tasks.md`
(the steps). Then either:

- **Change it:** comment on the PR and push edits yourself, or answer on the
  issue and add `ready-for-spec` again for a fresh draft.
- **Approve it:** mark the PR ready and **merge it**, or add `spec-approved` to
  the issue. Either one is the approval, and the build starts by itself.

If the issue also has **`ux-required`**, the spec's UI/UX section says the
feature changes the interface. Merge the PR and go to step 3a before step 4.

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
`needs-ux` again. The build of a `ux-required` feature starts when the `ux:` PR
is merged.

### `design-system`: choose the design guideline (once per repo)

| | |
|---|---|
| Means | The issue holds the answers to "which design guideline do we follow" |
| Set by | **Setup labels** (opens the issue when there is no `DESIGN.md`) or the **Design guideline** issue form |
| Starts | Nothing by itself. Add `needs-ux` and the UX Agent writes `DESIGN.md` and `PRODUCT.md` as a `ux:` PR |

**What to do:** answer the questions, add `needs-ux`, review and merge the PR.
Every UI the agents build after that uses shadcn/ui components styled by
`DESIGN.md`.

### 4. `spec-approved`, then `being-built`: build it

| | |
|---|---|
| Means | The spec is approved, and the Dev Agent should build it |
| Set by | You (maintainer or admin): by merging the spec PR, or by adding the label |
| Starts | `agent-dev.md` (Dev Agent), through `roadmap.yml`, when **Needs first** is live, the design (if any) is merged and the stream has no other build. The label becomes `being-built` |
| Slack | "Spec approved", when a person adds the label |

**What to do:** nothing. The Dev Agent opens a draft PR; reviewing and merging it
is up to you. If you added the label while the spec PR was open, the build PR
contains the spec too, so close the spec PR after merging the build.

### 5. `on-hold`: paused

| | |
|---|---|
| Means | You paused the item, or the Dev Agent stopped: it depends on an open issue, the design is not merged, or `/speckit.analyze` found a gap in the spec |
| Set by | You, or the Dev Agent with a comment that says why |

**What to do:** solve what the comment names (fix a gap in the spec with a PR),
then add `spec-approved` again.

### 6. `build-pr-raised` (issue) and `agent-generated` (PR): review the code

| | |
|---|---|
| Means | A draft PR titled `feat: …` implements the spec and says `Closes #<issue>` |
| Set by | Dev Agent and `roadmap.yml`: `build-pr-raised` on the issue, `agent-generated` on the PR |
| Starts | CI, the Review Agent (comments against the spec's acceptance criteria), the security scan and then the Security Agent (one comment on what it found), and once the PR is marked ready, CodeRabbit and the AI review |

**What to do:** mark the PR **ready for review**, read the review comments
and the Security tab. To have the comments addressed, comment **`/fix`**
(optionally `/fix <what to focus on>`): the Fix Agent pushes a commit to the
PR, replies on each comment and posts a summary. To refine the UI, comment
**`/ui <command>`** (`/ui audit`, `/ui polish`, `/ui harden`, ...): the UI
Agent runs that impeccable command on the PR's UI files. Or push changes yourself.
Comment `/review` to run the AI review again after changes. Approve and merge: this is always a person's
decision. Merging closes the issue, its label becomes `live`, and Vercel deploys it if connected.

## Triage labels: when a workflow fails

Workflows that fail in a way someone must act on file an issue through
[`.github/actions/file-ci-failure-issue`](../.github/actions/file-ci-failure-issue/action.yml).
The rule behind it is in
[`.claude/skills/gha-ci-failure-triage`](../.claude/skills/gha-ci-failure-triage/SKILL.md).
Each issue gets `bug`, one priority and one component.

| Label | Means | What to do |
|---|---|---|
| `bug` | Something is broken. On every failure issue, and on issues from the **Bug** form | Failure issue: open the run linked in it and read the failing step. Your own bug: add `ready-for-spec` for the [short path](ROADMAP.md#bugs-take-a-short-path) |
| `production-error` | An error of the live app, kept up to date by `production-errors.yml` | Read the details in Sentry, then add `ready-for-spec` or `dropped`. A dropped one never comes back |
| `P1` + `urgent` | Production is affected: a deploy or migration failed | Act now: roll back or fix forward, then close the issue |
| `P2` | Merging or integration is blocked: CI, the security scan on `main`, Slack sync | Fix within the day. Keep the issue open until a run passes |
| `P3` | Advisory: AI review, benchmarks, warmups | Fix when convenient |

| Component | Filed by | Usual fix |
|---|---|---|
| `ci` | `ci.yml` | Run the tests locally and fix the failure |
| `deploy` | `deploy.yml`, when a production deployment on Vercel fails | Read the build log in Vercel, then roll back or fix ([SETUP.md](SETUP.md), step 2) |
| `slack` | `spec-slack.yml`, `spec-slack-sync.yml` | Check `SLACK_BOT_TOKEN`, that the bot is in the channel and its scopes. See the README's [Troubleshooting](../README.md#troubleshooting) |
| `error-sync` | `production-errors.yml` | The log names the setting to check. If Sentry refused the key, see [SETUP.md](SETUP.md#errors-of-the-live-app-sentry-optional) |
| `cost-report` | `cost-report.yml` | Read the run's log, then run **Cost report** by hand for that month. No agent is affected |
| `auto-fix` | `auto-fix.yml` | Read the run's log and look at the pull request yourself. Nothing more is started for that failure |
| `plan-issues` | `plan-issues.yml` | Read the run's log, fix the plan if it names a mistake, and start the workflow again. It creates only what is missing |
| `pr-pictures` | `ci.yml` and `pr-pictures-cleanup.yml` | Read the run's log. The pictures can still be downloaded from the run of the check `browser`, and its result is right |
| `roadmap` | `roadmap.yml` | Read the run's log; it names the issue it could not update. No agent starts until a run succeeds |
| `security` | `security.yml`, on `main` or the weekly run | Open **Security → Code scanning**. Upgrade the dependency, or rotate a leaked secret *and* remove it from history |
| `ai-review` | `ai-review.yml` | Check `GROQ_API_KEY`, the Groq quota and `AI_REVIEW_MODEL` |

Scheduled and repeating jobs reuse one open issue instead of filing one per
run. Close the issue when the job passes again.

## Who may add which label

| Label | Who | Why |
|---|---|---|
| `ready-for-spec` | write, maintainer, admin | Starts a paid agent run |
| `needs-ux` | write, maintainer, admin | Starts a paid agent run (design files only) |
| `spec-approved` | maintainer, admin | Starts an agent that writes code (its PR still needs your merge) |
| `/fix` comment | maintainer, admin | Starts an agent that pushes to the PR branch |
| The variable `AUTO_FIX_ATTEMPTS` | admin | Lets a failed check start the Fix Agent, up to that many times per PR |
| `/ui` comment | maintainer, admin | Starts an agent that may push UI changes to the PR branch |
| `idea`, `on-hold`, `dropped`, `waiting-for-you`, priority and stream labels | Anyone who can label | They only plan or pause |
| Everything else | Agents and workflows | Shows state |

A label added by another workflow with the default `GITHUB_TOKEN` does not
start other workflows. That is why the agents need the GitHub App (Level 4)
before their labels can start the Slack and alert workflows. `roadmap.yml` does
not need it: it also runs when an agent finishes.
