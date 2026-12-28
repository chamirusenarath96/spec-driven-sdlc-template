# Code review: CodeRabbit + the Review Agent

This repo runs **two** automated reviewers on every PR, and they do
different jobs on purpose:

| | [CodeRabbit](https://coderabbit.ai) | Review Agent (`.claude/agents/review-agent.md`) |
|---|---|---|
| What it checks | General code quality, bugs, security (OWASP-style issues, secrets via `gitleaks`), style | The diff against the linked spec's acceptance criteria in `specs/NNN-slug/spec.md` |
| Knows about this repo's specs? | Only what `path_instructions` in `.coderabbit.yaml` tells it — informationally, not as its main job | Yes — reads `spec.md` and `tasks.md` directly, that's its whole purpose |
| Can block merge? | No (`request_changes_workflow: false`) | No (`COMMENT` reviews only); a human approves |
| Runs on | Every non-draft PR (agent PRs once marked ready) | `feat:` or `agent-generated` PRs |
| Setup | GitHub App install + Slack connection, both in CodeRabbit's own dashboard | The `review` routine: see [ROUTINES.md](ROUTINES.md) |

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
   your Slack workspace. This is CodeRabbit's own integration; CodeRabbit
   posts its own review summaries once you've connected it.

Once both are done, `.coderabbit.yaml` (already committed) takes effect on
the next PR — no further action needed in this repo.

## Lessons from reviews

When you correct the same thing in two pull requests, it can become a rule that every
agent reads before it starts: [LESSONS.md](LESSONS.md).

1. Run `/lessons` in a Claude Code session, for example once a month. It uses your
   Claude plan.
2. It reads what people with write access wrote on the last 100 merged pull requests.
   Comments of bots, the Review Agent included, don't count, nor do comments that a
   Claude Code session wrote in your name.
3. It shows you what was repeated, what came up only once, and where people disagree.
   If you agree, it opens a pull request with one short line per lesson.
4. **Merge it to accept.** If you close it, the same comments are not proposed again.

The Review routine checks a changed list (`scripts/lessons.sh check`), which keeps it short: at most 20 lessons of 200 characters, each with two
merged pull requests behind it. The project rules win over a lesson. If a test or a lint
rule could catch a mistake, prefer that. To drop a lesson, delete its line in a pull
request.

## Why CodeRabbit doesn't auto-approve here

Merging is a human decision in this template, so neither automated reviewer
approves or blocks. To let CodeRabbit gate on code quality, set
`request_changes_workflow: true` and add its check to your branch ruleset.

## What's excluded from CodeRabbit's review, and why

`.coderabbit.yaml`'s `path_filters` excludes `specs/**`, `.specify/**`, and
`docs/**` — those are spec-kit artifacts and this template's own
documentation, not application code, and the Review Agent already reads
`spec.md` directly against the diff. `ignore_title_keywords: ["spec:"]`
also skips the Research Agent's spec-only PRs entirely (they are titled
`spec: …`, see `.claude/routines/research.md`), since there's no code in them to
review.
