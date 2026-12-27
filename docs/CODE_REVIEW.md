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
   [SETUP.md](SETUP.md#5-connect-slack). This is CodeRabbit's own
   native integration — it does **not** go through this repo's
   `.github/actions/slack-notify` composite action or the
   `SLACK_WEBHOOK_URL` secret; CodeRabbit posts its own review summaries
   directly once you've connected it.

Once both are done, `.coderabbit.yaml` (already committed) takes effect on
the next PR — no further action needed in this repo.

## Free review + security stack

For review and security at zero cost, two layers run as plain Actions
workflows. No single tool does both well, so they are stacked:

| Layer | Workflow | Tools | Setup |
|---|---|---|---|
| 1. AI review | [`ai-review.yml`](../.github/workflows/ai-review.yml) | [AI Code Reviewer](https://github.com/mara-werils/ai-code-reviewer) on Groq's free tier (Llama 3.3 70B) | `gh secret set GROQ_API_KEY` ([free key](https://console.groq.com)). Skips without it |
| 2. Security scan | [`security.yml`](../.github/workflows/security.yml) | [Trivy](https://github.com/aquasecurity/trivy) (SCA, secrets, IaC), [Gitleaks](https://github.com/gitleaks/gitleaks) (secrets in history), [Semgrep](https://github.com/semgrep/semgrep) (SAST) | None |

**Layer 1** posts a summary and inline comments with suggested code blocks
(one-click "Commit suggestion") on every ready PR, skipping drafts and
`spec:` PRs like CodeRabbit does. Comment `/review` on a PR to run it again;
only owners, members and collaborators can trigger it. It is a free
alternative to CodeRabbit for private repos, or runs alongside it. It
comments only, never approves or blocks. Set the repo variable
`AI_REVIEW_MODEL` to use another Groq model.

**Layer 2** runs on PRs, pushes to `main`, weekly (new CVEs in unchanged
dependencies) and on demand. Each scanner's SARIF goes to the **Security →
Code scanning** tab and is attached to the run. The job fails on a leaked
secret, a HIGH/CRITICAL Trivy finding or an ERROR-level Semgrep finding; add
the `trivy`, `gitleaks` and `semgrep` checks to your `main` ruleset to make
that block merges. Code scanning on a private repo needs GitHub Advanced
Security; without it the upload is skipped with a warning and the SARIF
artifacts still hold the results.

**Pinning.** Every action (GitHub's own `actions/*` included) and image in both workflows is pinned
to a commit SHA or image digest. In March 2026 76 of trivy-action's 77 tags
were force-pushed to credential-stealing code
([CVE-2026-33634](https://github.com/aquasecurity/trivy/security/advisories/GHSA-69fq-xp46-6x23)),
and the AI reviewer is a small community project that runs with a token that
can write PR comments. Read the upstream diff before moving a pin.

## Lessons from reviews

When you correct the same thing in two pull requests, it can become a rule that every
agent reads before it starts: [LESSONS.md](LESSONS.md).

1. Run `/lessons` in a Claude Code session, for example once a month. It uses your
   Claude plan and no Copilot credits.
2. It reads what people with write access wrote on the last 100 merged pull requests.
   Comments of bots, the Review Agent included, don't count, nor do comments that a
   Claude Code session wrote in your name.
3. It shows you what was repeated, what came up only once, and where people disagree.
   If you agree, it opens a pull request with one short line per lesson.
4. **Merge it to accept.** If you close it, the same comments are not proposed again.

The check `test` keeps the list short: at most 20 lessons of 200 characters, each with two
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
also skips the Research Agent's spec-only PRs entirely (see
`agent-research.md`'s `title-prefix: "spec: "`) since there's no code in
them to review.
