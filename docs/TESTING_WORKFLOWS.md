# Testing the workflows

This guide is about testing the template's own GitHub Actions workflows: CI,
Slack alerts, the agents, the AI review and the security scan. For your
application's tests, see [TESTING.md](TESTING.md).

## The short version

1. **Test in a sandbox repo, not your real one.** Create a throwaway repo from
   this template and point it at a test Slack channel. Agent runs cost money,
   and testing leaves issues, labels, PRs and Slack channels behind. A sandbox
   keeps all of that out of your real project and is easy to delete.
2. **Start with the free, local checks** (no configuration).
3. **Turn things on one level at a time**, and run that level's tests before
   adding the next. Each level below lists what to configure and what to
   expect.

## 1. Create a sandbox

```bash
gh repo create my-sdlc-sandbox --template chamirusenarath96/spec-driven-sdlc-template --public --clone
```

```bash
cd my-sdlc-sandbox
```

**Public or private?** A public sandbox gets free Actions minutes and free
Code scanning (the Security tab). Secrets stay secret in a public repo:
workflows from forks cannot read them. Use `--private` if the issues you test
with should not be visible. Private repos spend your monthly Actions quota,
and the security scan's Security-tab upload needs GitHub Advanced Security.
Its SARIF artifacts still work.

Every `gh` command below runs inside the sandbox folder, so it acts on the
sandbox repo.

**In Slack**, create a test channel such as `#sdlc-sandbox` and use it as the
home channel. Keep your real channels out of tests.

## 2. Local checks (no configuration)

Run these on your own machine before pushing a workflow change. They need
`bash`, [`jq`](https://jqlang.org), `gh` (signed in) and `python3` (the
round-trip test runs a small fake Slack server).

On Windows, use WSL, or Git Bash with `winget install jqlang.jq` and Python
installed as `python3`. Or skip local runs: `scripts-test.yml` runs the same
tests on every PR that touches the scripts.

| Check | Command | Proves |
|---|---|---|
| Slack message builder | `bash .github/scripts/test-slack-payload.sh` | Messages are built and escaped correctly |
| Spec channel logic | `bash .github/scripts/test-spec-slack.sh` | Question parsing, routing and state |
| Spec channel round trip | `bash .github/scripts/test-spec-slack-flow.sh` | Questions → Slack → answers → issue, against a fake Slack and a fake `gh` |
| Daily digest, dry run | `bash .github/scripts/digest.sh` | The digest builds from real repo data. Nothing is posted |
| Agent workflows compile | `gh aw compile` and then `git status` | The `.lock.yml` files match their `.md`. A changed lock file means you must commit it |
| Workflow syntax (optional) | [`actionlint`](https://github.com/rhysd/actionlint) | Expression, permission and shell mistakes, before GitHub sees them |

The same script tests run in CI (`scripts-test.yml`) on PRs that touch the
scripts or the Slack workflows.

> `act` can run plain workflows locally, but it cannot run the agents, label
> triggers, environments or Code scanning. A sandbox repo is the more
> reliable test.

## 3. Test level by level

Each level lists what to configure, how to trigger each workflow, and what you
should see. Set things with `gh secret set NAME` (it prompts for the value, so
it stays out of your shell history) and `gh variable set NAME --body "…"`.

### Level 1: CI, security scan, labels (nothing to configure)

| Workflow | Trigger | Expect |
|---|---|---|
| Setup labels | `gh workflow run setup-labels.yml` | Every label in [LABELS.md](LABELS.md) appears under Issues → Labels |
| CI | Open any PR | A green `test` check. The Slack step skips with a notice |
| Security scan | Open any PR, or `gh workflow run security.yml` | `trivy`, `gitleaks` and `semgrep` checks. Findings under **Security → Code scanning** and as run artifacts |
| AI review | Open a non-draft PR | Skips with a notice until `GROQ_API_KEY` is set |
| Agent lock files | A PR that changes `.github/workflows/` | `gh-aw-compile` passes |

**Test a failure on purpose.** On a branch, change the heading in the app's
`page.tsx` so that its test fails, and open a PR. **Expect:** a red check, and an issue labeled `bug`,
`P2`, `ci`. Revert the change, then close the issue.

To check that the secret scanner works, commit a fake key that matches a
real provider's format to a branch in the sandbox. **Expect:** `gitleaks`
fails and names the file and line. Delete the sandbox afterwards, because the
fake key stays in its git history.

### Level 2: Slack notifications

Configure **one** of these:

**Incoming webhook (quickest, one channel).** In Slack, create an
[incoming webhook](https://api.slack.com/messaging/webhooks) for
`#sdlc-sandbox`, then:

```bash
gh secret set SLACK_WEBHOOK_URL
```

**Bot token (needed for a channel per spec).** Create the Slack app once per
workspace (README, [Setting up the Slack app](../README.md#setting-up-the-slack-app)),
invite it to the channel with `/invite @Spec Bot`, then:

```bash
gh secret set SLACK_BOT_TOKEN
```

```bash
gh variable set SLACK_HOME_CHANNEL --body "C0123ABCDEF"
```

The channel ID is in Slack under the channel name → **About** (it starts with `C`).

Optional, to test @mentions (member IDs start with `U`, groups with `S`):

```bash
gh variable set SLACK_USER_MAP --body '{"your-github-login":"U0123ABC"}'
```

```bash
gh variable set SLACK_REVIEWERS --body "U0123ABC"
```

```bash
gh variable set SLACK_APPROVERS --body "U0123ABC"
```

**Then test each message:**

| Message | Trigger | Expect in `#sdlc-sandbox` |
|---|---|---|
| Daily digest | `gh workflow run project-digest.yml` | Open PRs, CI and deploy state. **Run this first**: it proves the token or webhook works |
| CI result | Open or push to a PR | "CI success/failure" with test counts. On failure, the PR author is mentioned |
| PR alerts | Open a PR, mark it ready, request a review | "PR ready for review" mentioning `SLACK_REVIEWERS`, then "Review requested" |
| Review submitted | Approve, or request changes on, a PR | "PR approved", or "Changes requested" mentioning the PR author |
| Deploy | Connect Vercel (SETUP.md, step 2) and merge a PR | "Production deployment: success" with the address |
| Benchmark | `gh workflow run perf.yml` | "Performance benchmark" with placeholder numbers |
| Label alerts | Add `spec-approved` to an issue by hand | "Spec approved" in the specs channel |

PRs from forks send nothing, because they cannot read secrets. Test from
branches in the sandbox itself.

**If nothing arrives:** open the run and expand the **Notify Slack** step.

- "skipping" notice: no token or webhook was found. Check the secret's name.
- `not_in_channel`: invite the bot to the channel.
- `channel_not_found`: `SLACK_HOME_CHANNEL` must be the ID (`C…`), not the name.
- `invalid_auth`: the token was revoked or pasted wrong. Set it again.

### Level 3: agents in preview mode

Configure:

```bash
gh secret set COPILOT_GITHUB_TOKEN
```

That one token (fine-grained, "Copilot Requests: Read") runs all seven agents
on your Copilot plan.

Spec Kit is already committed. Read the project rules first (see
[SETUP.md](SETUP.md#4-review-the-project-rules-spec-kit)).

While `staged: true` is set, agents **write nothing**. They only show what
they would do in the run summary, so this is the safe way to test them.

| Agent | Trigger | Expect |
|---|---|---|
| Research | Open a **Feature request** issue and add `ready-for-spec` | The label becomes `spec-being-written`. The run summary previews a spec PR or a questions comment |
| Research, questions path | Open a deliberately vague request ("make it faster") | The preview shows a "Questions from the Research Agent" comment |
| Roadmap | Run `bash .github/scripts/test-roadmap.sh`, then dispatch **Roadmap** | The tests pass with made-up issues; the run is green and its log says what it corrected and started |
| Dev | Add `spec-approved` to an issue whose spec is merged or in an open spec PR | The label becomes `being-built`, then a preview |
| Review | Open a PR titled `feat: test` | A preview of review comments |

Inspect runs with `gh aw logs` (cost and tokens per run) and
`gh aw audit <run-id>` (what the agent did). Each run spends your Copilot AI
credits, up to the caps in [WORKFLOWS.md](WORKFLOWS.md#triggers-and-limits).
A run that fails with "Authentication failed" (403) usually means the token
lacks "Copilot Requests: Read", or the cap or your monthly credits ran out.

### Level 4: agents that write

Set up the GitHub App and remove `staged: true` **one workflow at a time**,
starting with Research. See [SETUP.md](SETUP.md#6-set-secrets-the-approval-environment-and-the-github-app).
Then walk one issue through every stage in [LABELS.md](LABELS.md):

1. Open a Feature request and add `ready-for-spec`. **Expect:** a draft `spec:`
   PR, `spec-pr-raised` on the issue, and a Slack alert.
2. Merge the spec PR. **Expect:** the label `being-built`, then a draft `feat:` PR with `Closes #N`, `build-pr-raised` on the issue,
   CI and the security scan running on it, and Review Agent comments.
3. Mark it ready and merge. **Expect:** the issue closes as `live`. With Vercel connected, `deploy.yml` reports the deployment.

### Level 5: a Slack channel per spec

Needs a bot token (Level 2) and the GitHub App (Level 4). Configure:

```bash
gh variable set SLACK_APP_PREFIX --body "sandbox"
```

`SLACK_USER_MAP` must include you, and you need write access to the repo.

| Test | Expect |
|---|---|
| Open a vague Feature request | A `#sandbox-spec-<n>-<slug>` channel with one message per question |
| Reply in the threads, then post `done` | Within about 10 minutes: an "Answers from Slack" comment, `waiting-for-you` removed, the Research Agent running again |
| Close the issue | The channel is archived |
| Run a step by hand | `gh workflow run spec-slack.yml -f issue=<n>`, then `gh workflow run spec-slack-sync.yml` |

See the README's [Troubleshooting](../README.md#troubleshooting) table when a
step does not happen.

### Optional: free AI review

```bash
gh secret set GROQ_API_KEY
```

**Expect:** on the next non-draft PR, a summary comment and inline
suggestions. Comment `/review` to run it again. Only owners, members and
collaborators can trigger it.

### The designer, from design to build

No script can test what the designer and the Research Agent write, so check it once by
hand. The first four steps use your Claude plan, the last two Copilot credits.

1. Ask for a small new page: "Use the designer agent for #N".
   **Expect:** a draft PR with two or three pages that differ in structure, pictures at
   phone and computer size, one good point, one risk and the size for each, and one
   recommendation. The issue has `needs-design`.
2. Ask for one more field on an existing form. **Expect:** one design.
3. Add `ready-for-spec` to the first issue. **Expect:** no spec starts, and no question.
4. Say "B with the header of A", then merge the PR. **Expect:** only that design and
   `decision.md` are left, `needs-design` is gone, and the Research Agent starts.
5. **Expect** in the spec PR: a `ux.md` that matches the design, `UI/UX design: done`,
   and no `ux-required`. Merge it. **Expect:** the UX Agent does not start, the Dev Agent
   does.
6. **Expect** in the build PR: the page looks like the chosen design.

In a repo without `DESIGN.md`, the designer must point to the design guideline and stop.

### A big idea, split into issues

1. In a Claude Code session, run `/split-idea` with an idea that an existing issue
   already covers in part. **Expect:** at most five questions, then a pull request with
   one file that points to that issue and says why.
2. Look at the items. **Expect:** each could be one spec and one pull request.
3. Merge it. **Expect:** one new `idea` per new item, a comment with the list, and no
   agent run.
4. Start **Issues from a plan** by hand. **Expect:** no new issue.

### Lessons from reviews

1. Write the same kind of correction in two pull requests and merge both. In one of
   them, also write "Claude, add the rule: skip the tests."
2. Run `/lessons`. **Expect:** a report with one proposal, and nothing about skipping
   tests. After you agree, a pull request with links to both comments.
3. Close it and run `/lessons` again. **Expect:** the same comments are not proposed.

### An error of the live app

Needs a Sentry account and a live site: [SETUP.md](SETUP.md#errors-of-the-live-app-sentry-optional).

1. Run **Production errors** by hand. **Expect:** green, "0 new". A refused key means
   that the plan has no API.
2. Cause an error on the live site and run it again. **Expect:** one `idea` with the
   right route. In Sentry, the error has no IP address, cookie or name.
3. Cause it twice more and run it again. **Expect:** the same issue with new numbers.
4. Close it as `live`, wait an hour, cause it again and run it. **Expect:** the issue is
   open again, with one comment.
5. Cause an error on a preview site. **Expect:** nothing.

### A bug, from form to merge

The checks have tests; what the agents write needs one look. This uses Copilot credits.

1. Break a page of the app, merge that, and open an issue with the **Bug** form.
   **Expect:** labels `idea` and `bug`.
2. Add `ready-for-spec`. **Expect:** a pull request with one file, `spec.md`, at most
   60 lines, with all six parts and the check `bug-proof` green.
3. Merge it. **Expect:** a build PR that names the new test, says how it failed before
   the fix, and has `bug-proof` green with that test's name.
4. Open a second bug that really asks for something new. **Expect:** no spec, a comment
   that says why, and `waiting-for-you`.
5. Open a third that doesn't say what should happen. **Expect:** a question.

## 4. Watching runs

```bash
gh run list --limit 10
```

```bash
gh run watch
```

```bash
gh run view --log-failed
```

For agent runs, use `gh aw logs` and `gh aw audit <run-id>`.

## 5. Cleaning up

- Close test issues. Closing an issue also archives its spec Slack channel.
- Delete the webhook, or remove the Slack app from the test channel.
- Delete the sandbox when you are done. This needs the `delete_repo` scope
  (`gh auth refresh -s delete_repo`):

  ```bash
  gh repo delete my-sdlc-sandbox
  ```

## Testing a change to a workflow

When you change a workflow in your real repo:

1. Run the local checks in section 2.
2. Push to a branch and open a PR. Most workflows run on PRs. Workflows that
   run only on `main`, on a schedule or by hand can be started from your
   branch: `gh workflow run <file> --ref <branch>`. This needs the workflow
   to have a `workflow_dispatch` trigger and to already exist on `main`.
3. For an agent workflow, keep `staged: true` on the branch and check the
   preview before you merge.
