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
   │ you
   ▼
[Spec approved]
   │ daily build run, or label: spec-approved; then approve agent-approval
   ▼
[Being built]       ── Dev Agent (stops if blocked or spec not merged)
   ▼
[Build PR raised]   ── draft PR; Review Agent comments; human approves and merges
   ▼
[Live]
```

Agents have no Notion access. A plain Actions workflow moves the items, based
on real GitHub events. See [NOTION_SETUP.md](NOTION_SETUP.md).

## Labels used

| Label | Meaning | Set by |
|---|---|---|
| `needs-spec` | Command: draft a spec (removed on start) | Human |
| `needs-clarification` | Questions are waiting for answers (mirrored to the spec's Slack channel; removed when answers come back) | Research Agent |
| `spec` / `spec-in-review` | Spec PR open | Research Agent |
| `spec-approved` | Command: implement (removed on start) | Human |
| `agent-generated` / `in-review` | Implementation PR open | Dev Agent |
| `blocked` | Waiting on another issue | Dev Agent |

## Agent personas

Full behavioral contracts live in `.claude/agents/`:

- [`research-agent.md`](../.claude/agents/research-agent.md)
- [`dev-agent.md`](../.claude/agents/dev-agent.md)
- [`review-agent.md`](../.claude/agents/review-agent.md)

Each is invoked by the matching workflow in `.github/workflows/agent-*.md`
(see [WORKFLOWS.md](WORKFLOWS.md) for trigger details and budget controls).

[CodeRabbit](https://coderabbit.ai) also reviews every PR (see
[CODE_REVIEW.md](CODE_REVIEW.md)), but it's not part of this state machine —
it's a general-purpose reviewer that leaves comments, not a gate.

## Human checkpoints

1. **Approving a spec:** merge the spec PR, then set Spec approved in Notion or
   add `spec-approved` on the issue.
2. **Starting implementation:** approve the `agent-approval` environment.
3. **Merging:** always a human. The Review Agent only comments.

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
