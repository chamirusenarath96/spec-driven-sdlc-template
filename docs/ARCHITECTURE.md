# Architecture

This repo runs a **spec-driven, agent-run SDLC**: a GitHub issue becomes a
spec, an approved spec becomes code, and every PR is reviewed against the
spec that produced it. Planning happens in a Notion roadmap; everything else
uses GitHub-native primitives, with no agent orchestrator.

![Animated architecture diagram; the README describes each step](images/architecture.svg)

## Why these choices

| Decision | Rationale |
|---|---|
| Notion for the roadmap, GitHub Issues for the work | Planning, ordering and decisions are easier in Notion than on a GitHub board. To avoid two sources of truth, each side owns different facts: people decide in Notion, and everything that happened is copied from GitHub by one plain workflow that can be re-run safely. The agents never see the Notion token. |
| GitHub Spec Kit structure (`specs/NNN-slug/{spec,research,plan,tasks}.md`) | Battle-tested spec schema any human or agent (Copilot, Cursor, Claude) can read without custom tooling. |
| GitHub Agentic Workflows (`gh-aw`) for triggering agents | Native `schedule:`/event triggers, compiles Markdown → Actions YAML, and enforces a **safe-outputs** boundary (writes only through declared actions like `create-pull-request`) so autonomous runs can't freelance. |
| Claude Code subagents (`.claude/agents/*.md`) for the personas | Versioned, reusable, isolated-context agent definitions usable from `gh-aw` and local Claude Code. |
| Plain GitHub Actions + Slack webhook for CI/deploy | Standard, zero new dependency, one webhook per repo. |
| One Slack bot per workspace, one channel per spec, answers synced back by a self-disabling scheduled job | No server to run: GitHub Actions cannot receive Slack events, so answers are read on a schedule that only runs while questions are open. The issue stays the source of truth, so the agent never needs Slack access. A relay (for example a Cloudflare Worker on Slack's Events API) can replace the schedule later for instant replies. |

## The three agents

See [AGENTS.md](AGENTS.md) for the full state machine. Summary:

1. **Research Agent** (`.claude/agents/research-agent.md`) — issue → spec.
2. **Dev Agent** (`.claude/agents/dev-agent.md`) — approved spec → PR.
3. **Review Agent** (`.claude/agents/review-agent.md`) — PR → advisory review;
   a human merges.

Each agent runs through a matching event-triggered `.github/workflows/agent-*.md`
gh-aw workflow (see [WORKFLOWS.md](WORKFLOWS.md)). Tests, deploys and
notifications stay in plain Actions.

## What this template does not decide for you

This is a stack-agnostic template — it has no opinion on your language,
framework, or deploy target. Fill in:

- The `TODO` steps in `.github/workflows/ci.yml` / `deploy.yml`.
- Your actual application code (there is none scaffolded here).
- This section: once you pick a stack, replace this paragraph with what it
  is and why, so agents reading this file have that context too.

## Known limitations

- `gh-aw` is young and its frontmatter changes between releases. This template
  pins v1.4.8; bump deliberately and recompile.
- gh-aw does not accept Claude subscription OAuth tokens. Claude needs an API
  key or Workload Identity Federation.
