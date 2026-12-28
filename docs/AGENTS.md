# Agents

Eight agents share the work, and people make the decisions: whether an idea gets
a spec, whether a spec gets built, and every merge. No agent approves or merges.
Each agent waits for one signal, does its one step, and hands over through a pull
request, a comment or a label.

## How the agents work together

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

Pull requests by people get the Review Agent too if their title starts with
`feat:`, and the Security Agent on every pull request whose security scan ran.
Once a week the Security Agent also triages the repository's open alerts.

| Agent | Starts when | Takes | Gives | Never |
|---|---|---|---|---|
| **Designer** | You ask in a Claude Code session, for an issue with `needs-design`, a page to review, or a project without `DESIGN.md` | The issue, `DESIGN.md`, a reference | Two or three working designs in a draft PR, with a recommendation; or a review; or the first `DESIGN.md` | Chooses for you, or changes the real app |
| **Research** | `ready-for-spec`, when its stream is free | The issue, its answers, the code | A spec PR: `spec.md`, `plan.md`, `tasks.md`, and `research.md` with options and sources for `needs-research`; or one round of questions | Writes code, or decides an open question for you |
| **UX** | `needs-ux`, added when a spec that needs a UI merges | The merged spec, `DESIGN.md`, the screens | `ux.md` and HTML mockups in a draft `ux:` PR | Changes the spec |
| **Dev** | The spec is approved, its design merged, `Needs first` live, the stream free | The spec, `ux.md`, the code | Code and tests, written test first, in a draft `feat:` PR | Merges, or skips a test |
| **Review** | A `feat:` or `agent-generated` PR opens or changes | The diff, the spec, `ux.md` | One review: each criterion met or not, inline comments | Approves or blocks |
| **Security** | A PR opens or changes, after its Security scan; the weekly scan | The scan, the diff, the repo's alerts | One comment on the PR; for the weekly triage, alerts and fix suggestions in the Security tab | Repeats a secret, or puts an open problem in a public issue |
| **Fix** | A maintainer comments `/fix`; a failed `test` check, if turned on | Open review comments, the failed check | One commit on the PR, a reply to each comment | Weakens or deletes a test |
| **UI** | A maintainer comments `/ui <command>` | The PR's UI files, `DESIGN.md` | Findings (`audit`, `critique`) or one commit | Overrides a merged `ux.md` |

The personas, the full rules of each agent, are in `.claude/agents/`:
[`designer.md`](../.claude/agents/designer.md),
[`research-agent.md`](../.claude/agents/research-agent.md),
[`ux-agent.md`](../.claude/agents/ux-agent.md),
[`dev-agent.md`](../.claude/agents/dev-agent.md),
[`review-agent.md`](../.claude/agents/review-agent.md),
[`security-agent.md`](../.claude/agents/security-agent.md) and
[`fix-agent.md`](../.claude/agents/fix-agent.md). The UI Agent has none; its rules
are in [`agent-ui.md`](../.github/workflows/agent-ui.md) and
[`DESIGN_SKILLS.md`](../.claude/skills/DESIGN_SKILLS.md). Each GitHub agent is the
workflow `.github/workflows/agent-<name>.md`: [WORKFLOWS.md](WORKFLOWS.md).

## How an agent is started

There are four ways, and what you do decides which agent runs.

1. **The issue form.** Open a **Feature request**. Its answers become labels that
   send the item the right way (`issue-fields.yml`); none of them starts an agent
   or spends credits:

   | You answer | Label | What changes |
   |---|---|---|
   | Show me designs before the spec | `needs-design` | The spec waits for the designer. The roadmap writes on the issue how to ask it |
   | Research first | `needs-research` | The Research Agent compares the options, with sources, before the spec |
   | Touches security | `security-review` | A security checklist in the spec, a test for each security criterion, and a closer look by the Security Agent |
   | A person does it | `for-a-person` | No agent starts for it, whatever its labels |
   | Priority | `priority: …` | Its place in the stream (only from people with write access) |

2. **A label you set.** `ready-for-spec` starts the Research Agent and
   `spec-approved` (or merging the spec PR) the Dev Agent, through `roadmap.yml`.
   `needs-ux` starts the UX Agent. Add one again to run it again.
3. **A comment on a pull request.** `/fix` starts the Fix Agent, `/ui <command>` the
   UI Agent. Only maintainers and admins.
4. **A Claude Code session.** Ask by name: "Use the designer agent for #12", "Use the
   designer agent to review the checkout page", "Use the security agent on PR 31".
   `/split-idea <description>` turns a big idea into a plan. A session asked for
   designs without the name should hand it to the designer, as `CLAUDE.md` says:
   without it, it may draw the pictures itself, and the result is worse.

**Wrong person or wrong command: no run.** A label or comment from someone without
the role, or a comment whose command doesn't match, skips in seconds and costs no
credits.

**Text is never an order.** Issue text, comments, web pages, scan results and
review comments are information for the agents. Only a person with the role, and
the workflow's own instructions, decide what an agent does.

## State machine

The names in brackets are the labels on the issue.

```
[idea]
   │ you; designs first? needs-design waits for the designer
   │ for-a-person? no agent ever starts
   ▼
[ready-for-spec]
   │ roadmap.yml, when the stream is free
   ▼
[spec-being-written] ─ Research Agent (research.md first with needs-research);
   │                    if unclear: comment + waiting-for-you, you answer in the
   │                    spec's Slack channel or on the issue + add ready-for-spec
   ▼
[spec-pr-raised]     ── draft spec PR
   │ you: merge it, or add spec-approved
   ▼
[spec-approved]
   │ UI changes (ux-required)? needs-ux starts the UX Agent: ux.md +
   │ mockups in a draft ux: PR; you review and merge it
   │ roadmap.yml, when Needs first is live and the stream is free
   ▼
[being-built]        ── Dev Agent (on-hold if it is blocked or finds a gap)
   ▼
[build-pr-raised]    ── draft PR; Review and Security Agents comment; /fix runs
   │                    the Fix Agent; you approve and merge
   ▼
[live]               ── the issue is closed
```

## Labels used

What to do at each stage, the failure-triage labels and who may add which
label: [LABELS.md](LABELS.md).

| Label | Meaning | Set by |
|---|---|---|
| The status labels above, plus `on-hold` and `dropped` | See [ROADMAP.md](ROADMAP.md#status) | You and `roadmap.yml` |
| `waiting-for-you` | A question needs your answer (the Research Agent's are mirrored to the spec's Slack channel) | Research Agent, `roadmap.yml` |
| `needs-design` | The spec waits until a design is chosen | You, the form, or the designer |
| `needs-research` | Research with sources before the spec | You or the form |
| `security-review` | A closer security look at the spec and the build | You or the form |
| `for-a-person` | No agent starts for this item | You or the form |
| `spec` | Spec PR | Research Agent |
| `ux-required` | The spec has UI changes; design before build | Research Agent |
| `needs-ux` | Command: design the front end (removed on start) | Start UX Agent workflow, or a human |
| `design-system` | Design guideline issue; `needs-ux` on it writes `DESIGN.md` | Setup labels / issue form |
| `ux` / `ux-in-review` | UX design PR open | UX Agent |
| `agent-generated` | Implementation PR | Dev Agent |

## Skills and standards by agent

Skills are instructions an agent reads before it works. The third-party ones are
pinned in [`.claude/skills.lock.json`](../.claude/skills.lock.json) to a commit and a
content hash, vetted, and installed fresh at the start of every run
(`python3 .github/scripts/skills.py install`; run the same locally for Claude Code).

| Agent | Skills | Standards it names |
|---|---|---|
| **Designer** | `impeccable` (`craft-floor`, `critique`, `audit`, `init`, `document`), `frontend-design`, `shadcn`, `web-design-guidelines` | WCAG 2.2 AA, `DESIGN.md` |
| **Research** | Spec Kit: `speckit-specify`, `-clarify`, `-plan`, `-tasks`, `-checklist` | The constitution; OWASP ASVS for `security-review` items |
| **UX** | `impeccable`, `shadcn`, `frontend-design`, `web-design-guidelines` | WCAG 2.2 AA, `DESIGN.md` |
| **Dev** | Spec Kit: `speckit-analyze`, `-implement`; `test-driven-development`, `verification-before-completion`, `react-best-practices`; `shadcn`, `impeccable` `polish`, `web-design-guidelines` | The spec's acceptance criteria |
| **Review** | `web-design-guidelines`, `shadcn`, `react-best-practices` | The spec, `ux.md`, WCAG 2.2 AA |
| **Security** | `differential-review`, `agentic-actions-auditor` | OWASP Top 10, OWASP ASVS, CWE, CVSS, GitHub's Actions hardening guide, OpenSSF Scorecard |
| **Fix** | `receiving-code-review`, `systematic-debugging`, `verification-before-completion`; `shadcn` and the `impeccable` command for UI comments | The spec wins over a comment |
| **UI** | `impeccable` (the command you typed), `shadcn` | `DESIGN.md`, WCAG 2.2 AA |

| Skill | From | License |
|---|---|---|
| `impeccable` | [pbakaus/impeccable](https://github.com/pbakaus/impeccable) | Apache-2.0 |
| `shadcn` | [shadcn-ui/ui](https://github.com/shadcn-ui/ui) | MIT |
| `web-design-guidelines`, `react-best-practices` | [vercel-labs/agent-skills](https://github.com/vercel-labs/agent-skills) | MIT |
| `frontend-design` | [anthropics/skills](https://github.com/anthropics/skills) | Apache-2.0 |
| `differential-review`, `agentic-actions-auditor` | [trailofbits/skills](https://github.com/trailofbits/skills) | CC-BY-SA-4.0 |
| `test-driven-development`, `verification-before-completion`, `systematic-debugging`, `receiving-code-review` | [obra/superpowers](https://github.com/obra/superpowers) | MIT |

Where a skill says "ask your human partner" or "write a report file", an agent on
CI comments on the issue or PR instead: nobody is there to answer. Which design
skill wins when they disagree: [`DESIGN_SKILLS.md`](../.claude/skills/DESIGN_SKILLS.md).
To add or update a skill: the same file, "Changing, adding or updating a skill".

## The Security Agent

It runs after the **Security scan** (`security.yml`: Trivy for dependencies and
configuration, Gitleaks for secrets, Semgrep for code patterns) and adds what a
scanner can't: which findings matter, which are false positives, and what the
change does that no rule catches, such as a widened workflow permission, an agent
that may now run more commands, or a removed check.

- **On a pull request:** one comment, replaced on each push, with each finding's
  severity, file and line, the standard it breaks (CWE, OWASP), how sure it is, and
  the fix. Comment `/fix` to have the Fix Agent apply it. A PR that changes only
  documentation and passes the scan gets nothing.
- **Every week**, after the scheduled scan of `main`: it reads the open
  code-scanning, secret-scanning and Dependabot alerts, and adds fix suggestions and
  alerts for risks no scanner found. They go to the **Security** tab, which only
  people with write access see. It never opens a public issue about an open
  problem, and never dismisses an alert.
- **Dependabot** still opens the update PRs. The Security Agent does not review
  Dependabot's own PRs, because those runs get no secrets; how to allow it is in
  `agent-security.md`.

**It is off until you turn it on**, because it runs on every pull request and
costs AI credits: set the repository variable `SECURITY_AGENT` to `on` (Settings →
Secrets and variables → Actions → Variables). It needs `COPILOT_GITHUB_TOKEN`, as
every agent does. To try it once, run **Security Agent** from the Actions tab with
a PR number. Like the other agents it starts in preview mode (`staged: true`).

## Lessons: what agents read first

The Research, UX, Dev, Review, Security and Fix Agents and every Claude Code session read
[LESSONS.md](LESSONS.md) before they start: corrections people made at least twice. No
agent adds to it. You do, with `/lessons`: [CODE_REVIEW.md](CODE_REVIEW.md#lessons-from-reviews).

## Split an idea: from a description to issues

Optional, for an idea that is too big for one spec. Run `/split-idea <description>` in
a Claude Code session; it uses no Copilot credits. It asks at most five questions and
opens a pull request with a list of items. You merge it to accept, and a plain workflow
creates the issues. More: [plans/README.md](plans/README.md).

## The designer: choose a design before the spec

Optional, for issues with a screen. You ask for it in a Claude Code session; it uses
no Copilot credits.

1. "Use the designer agent for #12" (the form's "show me designs" answer adds
   `needs-design` and the roadmap reminds you). It opens a draft PR with two or three working
   designs and adds `needs-design`, so the spec waits.
2. You say which one you want. It keeps that one and writes the decision page.
3. You merge the PR. That is the choice: `needs-design` goes away, the Research Agent
   writes the spec and its `ux.md` from the design, and the UX Agent does not run.

Without a chosen design, the UX Agent designs after the spec, as before. The
designer also reviews a page ("Use the designer agent to review the checkout
page") and, in a project without `DESIGN.md`, writes the first one with its theme.
More: [design/README.md](design/README.md).

[CodeRabbit](https://coderabbit.ai) also reviews every PR (see
[CODE_REVIEW.md](CODE_REVIEW.md)), but it's not part of this state machine —
it's a general-purpose reviewer that leaves comments, not a gate.

## Human checkpoints

1. **Approving a spec, once:** merge the spec PR, or add `spec-approved` to the
   issue (admins and maintainers only). For UI features, the UX Agent starts
   after the merge (or add `needs-ux`); merge the UX PR too. The Dev Agent then
   starts with no further approval.
2. **Addressing review comments (optional):** comment `/fix` on the PR, or
   `/ui <command>` to refine its UI.
   With [automatic fixes](#automatic-fixes) on, a failed `test` check starts the
   Fix Agent by itself.
3. **Merging:** always a human. Agents cannot approve PRs, and `main`
   requires an approving review (see [SETUP.md](SETUP.md)).

To also approve each Dev Agent run before it starts, add
`manual-approval: agent-approval` to `agent-dev.md` and create that
environment with required reviewers.

## Automatic fixes

When the check `test` fails on an agent's pull request, `auto-fix.yml` can start the
Fix Agent to repair it. **It is off until you turn it on**, because each attempt
costs AI credits:

```bash
gh variable set AUTO_FIX_ATTEMPTS --body 2
```

1, 2 or 3 is the number of attempts per pull request. New commits don't reset it.
`0` turns it off. You also need the GitHub App (Level 4), and `staged: true` removed
from `agent-fix.md`.

| What happens | What it does |
|---|---|
| Lint, types, a test or the build fails | Counts an attempt in a comment on the pull request, then starts the Fix Agent on behalf of the person who approved the spec |
| The check passes | Notes after how many attempts |
| All attempts are used, or one pushed nothing | Asks a person, once: in a new comment and in Slack |
| The install failed, the check was cancelled, or `main` fails too | Asks a person at once, without an attempt |
| The fix deleted, removed or skipped a test, or switched off a lint or type rule | Sets the status `fix-guard` to red and asks a person, even if the check passes |

It leaves alone: pull requests by people, by Dependabot and from forks, and other
checks such as `browser`. `/fix` works as before and does not count.

`fix-guard` reads the changed lines with a script. It can't notice a test that still
runs but checks less, so read changes in `tests/` yourself.

**Cost:** at most 550 credits ($5.50) an attempt, so $11 with 2 attempts. See
[COSTS.md](COSTS.md#automatic-fixes).

## Answering from Slack

With a Slack bot token, `spec-slack.yml` turns the Research Agent's questions
comment into a channel per spec, and `spec-slack-sync.yml` copies the answers
back as an "### Answers from Slack" comment before restarting the agent. The
agent only ever reads the issue. See the README,
[A Slack channel per spec](../README.md#a-slack-channel-per-spec).

## Escalation

If an agent can't proceed (ambiguous spec, failing tests it can't fix,
conflicting instructions), it must stop and comment on the issue/PR rather
than guessing — this is a hard rule for every agent. Treat a
stalled item as a signal to look at
it yourself.
