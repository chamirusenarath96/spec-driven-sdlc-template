# Code review: CodeRabbit + the Review Agent

This repo runs **two** automated reviewers on every PR, and they do
different jobs on purpose:

| | [CodeRabbit](https://coderabbit.ai) | Review Agent (`.claude/agents/review-agent.md`) |
|---|---|---|
| What it checks | General code quality, bugs, security (OWASP-style issues, secrets via `gitleaks`), style | The diff against the linked spec's acceptance criteria in `specs/NNN-slug/spec.md` |
| Knows about this repo's specs? | Only what `path_instructions` in `.coderabbit.yaml` tells it — informationally, not as its main job | Yes — reads `spec.md` and `tasks.md` directly, that's its whole purpose |
| Can block merge? | No (`request_changes_workflow: false`) | No (`COMMENT` reviews only); a human approves |
| Runs on | Every non-draft PR (agent PRs once marked ready) | `feat:` or `agent-generated` PRs |
| Setup | GitHub App install + Slack connection, both in CodeRabbit's own dashboard | Already wired via `gh-aw` — see [WORKFLOWS.md](WORKFLOWS.md) |

Think of CodeRabbit as a fast, always-on first pass that catches the things
a general-purpose linter-plus-senior-engineer would catch, and the Review
Agent as the spec-conformance check. Neither approves anything: read both, then
decide.

## Setup

Two steps happen outside this repo, in CodeRabbit's own systems, and need
your GitHub/Slack account access to authorize — nothing here can do this
for you:

1. **Install the GitHub App**: go to
   [coderabbit.ai](https://coderabbit.ai), sign in with GitHub, and install
   the CodeRabbit app on this repository (or your whole org). This grants
   CodeRabbit read/write access to PRs — review it like you would any
   third-party GitHub App permission request.
2. **Connect Slack**: in CodeRabbit's dashboard, under Integrations, connect
   the same Slack workspace/channel you set up in
   [SETUP.md](SETUP.md#5-create-a-slack-webhook). This is CodeRabbit's own
   native integration — it does **not** go through this repo's
   `.github/actions/slack-notify` composite action or the
   `SLACK_WEBHOOK_URL` secret; CodeRabbit posts its own review summaries
   directly once you've connected it.

Once both are done, `.coderabbit.yaml` (already committed) takes effect on
the next PR — no further action needed in this repo.

## Why CodeRabbit doesn't auto-approve here

Merging is a human decision in this template, so neither automated reviewer
approves or blocks. To let CodeRabbit gate on code quality, set
`request_changes_workflow: true` and add its check to your branch ruleset.

## What's excluded from CodeRabbit's review, and why

`.coderabbit.yaml`'s `path_filters` excludes `specs/**`, `.specify/**`, and
`docs/**` — those are spec-kit artifacts and this template's own
documentation, not application code, and the Review Agent already reads
`spec.md` directly against the diff. `ignore_title_keywords: ["spec:"]`
also skips the Research Agent's spec-only PRs entirely (see
`agent-research.md`'s `title-prefix: "spec: "`) since there's no code in
them to review.
