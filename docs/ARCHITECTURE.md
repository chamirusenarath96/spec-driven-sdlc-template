# Architecture

This repo runs a **spec-driven, agent-run SDLC**: a GitHub issue becomes a
spec, an approved spec becomes code, and every PR is reviewed against the
spec that produced it. Planning, approvals and work all use GitHub-native
primitives, with no agent orchestrator.

![Animated architecture diagram; the README describes each step](images/architecture.svg)

## Why these choices

| Decision | Rationale |
|---|---|
| The roadmap is GitHub issues, with labels as the status | Plan, approval and code are in one place, with no second tool, token or copy that can drift. Labels, not a Projects board, because workflows, agents and Claude's cloud sessions can all read them; a board is only a view. |
| One plain workflow (`roadmap.yml`) starts the Research and Dev Agents | It checks who approved, respects order and dependencies, and never starts an item twice. Each run looks at every item, so a missed event repairs itself. |
| GitHub Spec Kit structure (`specs/NNN-slug/{spec,research,plan,tasks}.md`) | Battle-tested spec schema any human or agent (Copilot, Cursor, Claude) can read without custom tooling. |
| GitHub Agentic Workflows (`gh-aw`) for triggering agents | Native `schedule:`/event triggers, compiles Markdown → Actions YAML, and enforces a **safe-outputs** boundary (writes only through declared actions like `create-pull-request`) so autonomous runs can't freelance. |
| Claude Code subagents (`.claude/agents/*.md`) for the personas | Versioned, reusable, isolated-context agent definitions usable from `gh-aw` and local Claude Code. |
| Plain GitHub Actions + Slack webhook for CI/deploy | Standard, zero new dependency, one webhook per repo. |
| One Slack bot per workspace, one channel per spec, answers synced back by a self-disabling scheduled job | No server to run: GitHub Actions cannot receive Slack events, so answers are read on a schedule that only runs while questions are open. The issue stays the source of truth, so the agent never needs Slack access. A relay (for example a Cloudflare Worker on Slack's Events API) can replace the schedule later for instant replies. |

## The agents

See [AGENTS.md](AGENTS.md) for the full state machine. Summary:

1. **Research Agent** (`.claude/agents/research-agent.md`): issue → spec.
2. **UX Agent** (`.claude/agents/ux-agent.md`): spec that needs UI → `ux.md`
   and mockups (or `DESIGN.md` for a design guideline).
3. **Dev Agent** (`.claude/agents/dev-agent.md`): approved spec → PR.
4. **Review Agent** (`.claude/agents/review-agent.md`): PR → advisory review;
   a human merges.
5. **Fix Agent** (`.claude/agents/fix-agent.md`): `/fix` → a commit that
   addresses review comments.
6. **UI Agent** (`.github/workflows/agent-ui.md`): `/ui <command>` → a UI
   audit or refinement on a PR.
7. **Security Agent** (`.claude/agents/security-agent.md`): the Security scan of
   a PR → one comment on what matters and how to fix it; weekly → alert triage in
   the Security tab.
8. **Designer** (`.claude/agents/designer.md`): asked in a Claude Code session →
   designs to choose from before the spec. No workflow starts it.

How each is started, and which Spec Kit commands and skills each uses:
[README, The agents](../README.md#the-agents).

Each agent runs through a matching event-triggered `.github/workflows/agent-*.md`
gh-aw workflow (see [WORKFLOWS.md](WORKFLOWS.md)). Tests, deploys and
notifications stay in plain Actions.

## What this template does not decide for you

The template fixes no language, framework or host. It brings an optional Next.js
starter in `starters/nextjs`, previews through Vercel, and a `test` check that
works for any JavaScript app: see [SETUP.md](SETUP.md), step 2. Fill in:

- Your app, from the starter or your own.
- This section: once you pick a stack, replace this paragraph with what it
  is and why, so agents reading this file have that context too.

## Known limitations

- `gh-aw` is young and its frontmatter changes between releases. This template
  pins v1.4.8; bump deliberately and recompile.
- The agents run on GitHub Copilot with a personal access token, billed to its
  owner's AI credits. Personal repos cannot use the tokenless
  `copilot-requests: write` route, which needs an org with central billing.
- To run on Claude instead, gh-aw needs an Anthropic API key or Workload
  Identity Federation. It does not accept Claude subscription OAuth tokens.
