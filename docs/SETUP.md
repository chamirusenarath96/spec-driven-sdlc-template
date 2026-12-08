# Setup checklist for a new project from this template

Run through this once, in order, after clicking **Use this template**. Each
step says which tool it uses, the exact command, and what you should see
when it worked — if you don't see that, stop and fix it before moving on;
later steps assume earlier ones actually succeeded.

## Tools used, at a glance

| Tool | What it's for | You need an account/install? |
|---|---|---|
| [`gh`](https://cli.github.com/) (GitHub CLI) | Repo/secret/project setup, smoke-testing | Install + `gh auth login` |
| [`gh-aw`](https://github.github.com/gh-aw/) (`gh extension`) | Compiles the agent workflows into runnable Actions | `gh extension install github/gh-aw --pin v1.4.8` |
| [`specify-cli`](https://github.com/github/spec-kit) (Spec Kit) | Installs the `/speckit.*` commands the agents drive | `uv tool install specify-cli` (needs [`uv`](https://docs.astral.sh/uv/)) |
| Claude and Copilot (as gh-aw engines) | Run the agent personas, inside Actions | An Anthropic API key (or Workload Identity Federation) and a Copilot subscription. A Claude subscription OAuth token does **not** work with gh-aw |
| Slack incoming webhook | Where CI/deploy/perf/digest/agent notifications land | A Slack workspace you can add an app to |
| GitHub Projects (v2) | The pipeline's state machine / board | Nothing to install — a few clicks on github.com |
| [CodeRabbit](https://coderabbit.ai) (optional) | General-purpose automated code review on every PR, complementing the Review Agent — see [CODE_REVIEW.md](CODE_REVIEW.md) | Install the GitHub App at coderabbit.ai (your GitHub login, an OAuth-style grant only you can authorize) |

Nothing above is optional if you want the full pipeline working — but you
can stop after step 3 and just have a normal CI-only repo with none of the
agent automation, if that's all you need right now.

Every secret/key any of this needs is listed in one place in
[`.env.example`](../.env.example) — check there if you're ever unsure what
a workflow expects.

## 1. Clone and rename

```bash
gh repo clone <you>/<new-repo-name>
cd <new-repo-name>
```

**Expect:** a local clone with this template's full file tree.

## 2. Pick your stack and fill in the TODOs

- `.github/workflows/ci.yml`, `deploy.yml`, and `perf.yml` each have `TODO`
  steps — replace with your real setup/install/lint/test/deploy/benchmark
  commands. `ci.yml` and `perf.yml` also expect a handful of `$GITHUB_OUTPUT`
  values (test pass/fail counts, coverage, p50/p95 latency, etc.) — the
  comments in each file show the shape and a worked example for common
  tools.
- Add a short paragraph to `docs/ARCHITECTURE.md`'s "What this template does
  not decide for you" section describing your stack.
- Update `docs/TESTING.md` with where your tests actually live and how to
  run them.

**Expect:** no functional change yet — this just replaces placeholders with
real commands so the workflows in step 8 have something to report on.

## 3. Install and compile the agentic workflows

```bash
gh extension install github/gh-aw --pin v1.4.8
```

```bash
gh aw init
```

```bash
gh aw compile
```

**Expect:** a `.lock.yml` next to each `agent-*.md`. **Commit both.** The lock
file is what Actions runs; never edit it by hand. If you cannot run the
extension locally, open a PR: `gh-aw-compile.yml` compiles on a runner and
uploads the lock files as an artifact to commit. That check stays red until
the committed lock files match.

## 4. Install Spec Kit and establish the constitution

The Research and Dev Agent personas (`.claude/agents/research-agent.md`,
`dev-agent.md`) drive the real [Spec Kit](https://github.com/github/spec-kit)
slash commands (`/speckit.specify`, `/speckit.plan`, `/speckit.implement`,
etc.) — this step installs them.

```bash
# Requires uv: https://docs.astral.sh/uv/
uv tool install specify-cli --from git+https://github.com/github/spec-kit.git

specify init --here --ai claude
```

**Expect:** new files under `.claude/commands/speckit.*.md` and
`.specify/memory/`. Commit them — the GitHub Actions runner that later
executes `agent-research.md`/`agent-dev.md` only needs the Claude Code CLI,
not a live `specify` install; it reads these committed command files the
same way an interactive session would. (`--ai claude` matches this
template's agents; check `specify init --help` if the flag name has changed
since this was written — Spec Kit's CLI surface evolves between releases.)

Then, once, establish the project's non-negotiable principles — every spec
and plan the agents produce is checked against this:

```
/speckit.constitution Create principles focused on code quality, testing
standards, and whatever else this project must never compromise on.
```

**Expect:** `.specify/memory/constitution.md` populated with your
principles. This supersedes the placeholder templates this repo template
shipped under `.specify/templates/` — Spec Kit's own core templates take
over from there. See [`.specify/README.md`](../.specify/README.md).

## 5. Create a Slack webhook

In Slack: create (or reuse) a channel for this project, add an
[Incoming Webhook](https://api.slack.com/messaging/webhooks) app to it, and
copy the webhook URL. This one webhook feeds every notification this
template sends — see [WORKFLOWS.md](WORKFLOWS.md#slack-notifications) for
exactly what gets posted and when.

**Expect:** a URL shaped like `https://hooks.slack.com/services/…`.

## 6. Set secrets, the approval environment and the GitHub App

Every key is listed in [`.env.example`](../.env.example). Workflows read repo
secrets, not `.env`.

```bash
gh secret set ANTHROPIC_API_KEY
```

```bash
gh secret set COPILOT_GITHUB_TOKEN
```

```bash
gh secret set SLACK_WEBHOOK_URL
```

- **Keyless Claude (preferred for teams):** configure Anthropic Workload
  Identity Federation and use the commented `engine.auth` block in
  `agent-research.md`. For the Research and Dev agents, set it on the
  threat-detection engine as well.
- **Approval environment:** Settings → Environments → create `agent-approval`
  and add **required reviewers**. Without reviewers it approves nothing and
  the Dev Agent runs immediately.
- **Labels:** create `needs-spec`, `needs-clarification`, `spec`,
  `spec-in-review`, `spec-approved`, `agent-generated`, `in-review`, `blocked`.
- **GitHub App (before leaving staged mode):** PRs opened with the default
  `GITHUB_TOKEN` do not trigger CI, the Review Agent or Slack messages. Create
  an App (Contents, Pull requests, Issues: read and write), install it on this
  repo, set the variable `AGENT_APP_CLIENT_ID` and secret
  `AGENT_APP_PRIVATE_KEY`, uncomment `github-app:` in the Research and Dev
  workflows and `bots:` in the Review workflow, then recompile.
- Turn on secret scanning with push protection, and rotate keys every 90 days.

## 7. Create the GitHub Project

Follow [PROJECT_SETUP.md](PROJECT_SETUP.md) to create the board, the
`Status` field, and note the field/option IDs the agent workflows need.

**Expect:** a Project (v2) linked to the repo with the 8 Status options
listed in [AGENTS.md](AGENTS.md#state-machine).

## 8. Install CodeRabbit (optional but recommended)

`.coderabbit.yaml` is already committed, configured to complement the
Review Agent rather than compete with it (no auto-approve, spec-only PRs
skipped) — see [CODE_REVIEW.md](CODE_REVIEW.md) for why. Two things happen
outside this repo, in CodeRabbit's own dashboard, and need your account
access:

1. Install the GitHub App at [coderabbit.ai](https://coderabbit.ai) (sign in
   with GitHub, grant it access to this repo).
2. Optionally connect the same Slack channel from step 5, under CodeRabbit's
   own Integrations settings — this is separate from `SLACK_WEBHOOK_URL` and
   doesn't go through this repo's `slack-notify` action.

**Expect:** CodeRabbit leaves a review comment on the next PR you open,
within a minute or two of it opening.

## 9. Set branch protection (recommended)

Add a ruleset on `main`: require a pull request with one human approval and the
`test` check from `ci.yml`. Agents never approve or merge.

## 10. Smoke-test the pipeline (staged)

1. Open a **Feature request** issue (labeled `needs-spec` automatically).
   **Expect:** the Research Agent runs and shows previews in the run summary;
   nothing is written while `staged: true`.
2. Check the run with `gh aw logs` and `gh aw audit <run-id>`.
3. When the previews look right, set up the GitHub App (step 6), remove
   `staged: true` from one workflow at a time, recompile and commit.
4. Re-add `needs-spec`. **Expect:** a draft `spec:` PR and a Slack message.
5. Merge it, label the issue `spec-approved`, approve the `agent-approval`
   deployment. **Expect:** a draft `feat:` PR, CI, and a review comment.
6. Dispatch `perf.yml` and `project-digest.yml` once to check Slack.

## Not included, by design

- No Slack channel is created for you — step 5 is manual, once.
- No live GitHub Project is created for you (Projects have no
  template-repository equivalent) — step 7 is manual, once, per project.
- CodeRabbit's GitHub App isn't installed for you — step 8 requires an
  OAuth-style grant only you can authorize, and its Slack connection lives
  in CodeRabbit's own dashboard, not in this repo.
- No Copier CLI wiring for "ask questions, generate a stack-specific
  variant" — see the suggested build order in the original research doc
  (`docs/ARCHITECTURE.md`'s design notes): extract this template into a
  Copier template only after the loop has proven itself on one real project.
