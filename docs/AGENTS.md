# Agent pipeline

## Raising issues

What to build, and in what order, is planned in this repo's **GitHub issues**:
one issue per item, with labels as its status (see [ROADMAP.md](ROADMAP.md)).
An issue enters the pipeline in one of two ways:

1. **A person raises the ask.** Open an issue with the **Feature request**
   template (`.github/ISSUE_TEMPLATE/feature-request.md`), labeled `idea`. This
   is a *raw* ask: a paragraph of what's needed and why. When you want it, add
   `ready-for-spec`.
2. **Spec Kit fans a scoped spec out into per-task issues.** In a local
   session, `/speckit.taskstoissues` turns each task in `tasks.md` into its own
   issue. The CI agents do not do this.

People decide (`ready-for-spec`, `spec-approved`, `on-hold`, `dropped`, merging).
`roadmap.yml` records what happened and starts the agents.

## State machine

The names in brackets are the labels on the issue.

```
[idea]
   │ you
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
- The UI Agent (`/ui <command>`) has no persona file; its rules are in
  [`agent-ui.md`](../.github/workflows/agent-ui.md) and `DESIGN_SKILLS.md`.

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
3. **Merging:** always a human. Agents cannot approve PRs, and `main`
   requires an approving review (see [SETUP.md](SETUP.md)).

To also approve each Dev Agent run before it starts, add
`manual-approval: agent-approval` to `agent-dev.md` and create that
environment with required reviewers.

## Answering from Slack

With a Slack bot token, `spec-slack.yml` turns the Research Agent's questions
comment into a channel per spec, and `spec-slack-sync.yml` copies the answers
back as an "### Answers from Slack" comment before restarting the agent. The
agent only ever reads the issue. See the README,
[A Slack channel per spec](../README.md#a-slack-channel-per-spec).

## Escalation

If an agent can't proceed (ambiguous spec, failing tests it can't fix,
conflicting instructions), it must stop and comment on the issue/PR rather
than guessing — this is a hard rule in all three persona files. Treat a
stalled item as a signal to look at
it yourself.
