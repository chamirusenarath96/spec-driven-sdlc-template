# Agent pipeline

![Animated: the six agents, what starts each one, what it does, what you get and what you do next; the README lists the details](images/agents.svg)

## Raising issues

What to build, and in what order, is planned in this repo's **GitHub issues**:
one issue per item, with labels as its status (see [ROADMAP.md](ROADMAP.md)).
Open one with the **Feature request** template
(`.github/ISSUE_TEMPLATE/feature-request.md`); it starts as an `idea`. This is a
*raw* ask: a paragraph of what's needed and why. When you want it, add
`ready-for-spec`. Something broken? Use the **Bug** form: it takes a
[short path](ROADMAP.md#bugs-take-a-short-path), one page instead of a full spec.

People decide (`ready-for-spec`, `spec-approved`, `on-hold`, `dropped`, merging).
`roadmap.yml` records what happened and starts the agents.

## State machine

The names in brackets are the labels on the issue.

```
[idea]
   │ you; for a new screen, first choose a design (needs-design, see below)
   ▼
[ready-for-spec]
   │ roadmap.yml, when the stream is free
   ▼
[spec-being-written] ─ Research Agent; if unclear: comment + waiting-for-you,
   │                    you answer in the spec's Slack channel (copied back,
   │                    agent restarted) or on the issue + add ready-for-spec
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
[build-pr-raised]    ── draft PR; Review Agent comments; /fix runs the Fix
   │                    Agent on the comments; you approve and merge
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
| `needs-design` | The spec waits until a design is chosen | You, or the designer when you ask it |
| `spec` | Spec PR | Research Agent |
| `ux-required` | The spec has UI changes; design before build | Research Agent |
| `needs-ux` | Command: design the front end (removed on start) | Start UX Agent workflow, or a human |
| `design-system` | Design guideline issue; `needs-ux` on it writes `DESIGN.md` | Setup labels / issue form |
| `ux` / `ux-in-review` | UX design PR open | UX Agent |
| `agent-generated` | Implementation PR | Dev Agent |

## Agent personas

Full behavioral contracts live in `.claude/agents/`:

- [`research-agent.md`](../.claude/agents/research-agent.md)
- [`dev-agent.md`](../.claude/agents/dev-agent.md)
- [`review-agent.md`](../.claude/agents/review-agent.md)
- [`ux-agent.md`](../.claude/agents/ux-agent.md)
- [`fix-agent.md`](../.claude/agents/fix-agent.md)
- [`designer.md`](../.claude/agents/designer.md), which no workflow starts (next section)
- The UI Agent (`/ui <command>`) has no persona file; its rules are in
  [`agent-ui.md`](../.github/workflows/agent-ui.md) and `DESIGN_SKILLS.md`.

## Lessons: what agents read first

The Research, UX, Dev, Review and Fix Agents and every Claude Code session read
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

1. "Use the designer agent for #12." It opens a draft PR with two or three working
   designs and adds `needs-design`, so the spec waits.
2. You say which one you want. It keeps that one and writes the decision page.
3. You merge the PR. That is the choice: `needs-design` goes away, the Research Agent
   writes the spec and its `ux.md` from the design, and the UX Agent does not run.

Without a chosen design, the UX Agent designs after the spec, as before. More:
[design/README.md](design/README.md).

How each one works, and the full flow: [README, "The agents"](../README.md#the-agents).

The UX, Dev, Review, Fix and UI agents also read the design skills pinned in
`.claude/skills.lock.json` (impeccable, shadcn, web-design-guidelines,
frontend-design), installed at the start of each run and vetted first. They
build with shadcn/ui and follow `DESIGN.md`. Which agent uses which skill,
which wins when they disagree, and how skills are vetted and updated:
[`DESIGN_SKILLS.md`](../.claude/skills/DESIGN_SKILLS.md).

Each is invoked by the matching workflow in `.github/workflows/agent-*.md`
(see [WORKFLOWS.md](WORKFLOWS.md) for trigger details and budget controls).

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
