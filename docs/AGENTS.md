# Agent pipeline

## Raising issues

What to build, and in what order, is planned in the **Notion roadmap** (see
[NOTION_SETUP.md](NOTION_SETUP.md)). The agents work from **GitHub Issues**.
An issue enters the pipeline in one of three ways:

1. **From the roadmap.** An item set to Ready for spec becomes an issue at the
   next daily run, which also starts the Research Agent.
2. **Human raises the ask on GitHub.** Open an issue with the
   **Feature request** template (`.github/ISSUE_TEMPLATE/feature-request.md`)
   — auto-labeled `needs-spec`. This is a *raw* ask: a paragraph of what's
   needed and why, nothing more. It's the entry point for anything that
   doesn't have a spec yet.
3. **Spec Kit fans a scoped spec out into per-task issues.** In a local
   session, `/speckit.taskstoissues` turns each task in `tasks.md` into its own
   issue. The CI agents do not do this.

People decide in Notion (Ready for spec, Spec approved, On hold, Dropped).
What happened comes from GitHub: issues, labels and PRs are the record, and
`notion-roadmap.yml` copies it to Notion, never the other way around.

## State machine

The names in brackets are the item's Status in Notion.

```
[Idea] ─ you ─▶ [Ready for spec]
   │ daily spec run, or label: needs-spec
   ▼
[Spec being written] ─ Research Agent; if unclear: comment + needs-clarification,
   │                    human answers in the spec's Slack channel (copied back,
   │                    agent restarted) or on the issue + re-adds needs-spec
   ▼
[Spec PR raised]    ── draft spec PR; human reviews and merges
   │ UI changes (ux-required)? label: needs-ux
   ├──▶ UX Agent: ux.md + mockups in a draft ux: PR; human reviews and
   │    merges (the item's Status stays Spec PR raised)
   │ you
   ▼
[Spec approved]
   │ daily build run, or label: spec-approved (starts right away)
   ▼
[Being built]       ── Dev Agent (stops if blocked, spec or UX not merged)
   ▼
[Build PR raised]   ── draft PR; Review Agent comments; /fix runs the Fix
   │                   Agent on the comments; human approves and merges
   ▼
[Live]
```

Agents have no Notion access. A plain Actions workflow moves the items, based
on real GitHub events. See [NOTION_SETUP.md](NOTION_SETUP.md).

## Labels used

What to do at each stage, the failure-triage labels and who may add which
label: [LABELS.md](LABELS.md).

| Label | Meaning | Set by |
|---|---|---|
| `needs-spec` | Command: draft a spec (removed on start) | Human |
| `needs-clarification` | Questions are waiting for answers (mirrored to the spec's Slack channel; removed when answers come back) | Research Agent |
| `spec` / `spec-in-review` | Spec PR open | Research Agent |
| `ux-required` | The spec has UI changes; design before build | Research Agent |
| `needs-ux` | Command: design the front end (removed on start) | Start UX Agent workflow, or a human |
| `design-system` | Design guideline issue; `needs-ux` on it writes `DESIGN.md` | Setup labels / issue form |
| `ux` / `ux-in-review` | UX design PR open | UX Agent |
| `spec-approved` | Command: implement (removed on start) | Human |
| `agent-generated` / `in-review` | Implementation PR open | Dev Agent |
| `blocked` | Waiting on another issue | Dev Agent |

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

1. **Approving a spec:** merge the spec PR. For UI features, the UX Agent
   starts (or add `needs-ux`); merge the UX PR too. Then set Spec approved in
   Notion, or add `spec-approved` on the issue (admins and maintainers only).
   Either one starts the Dev Agent, with no further approval.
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
