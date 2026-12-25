# Setup checklist for a new project from this template

The short version is in the [README](../README.md#setup-start-small-add-as-you-need-it).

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
| GitHub Copilot (the gh-aw engine) | Runs all three agent personas, inside Actions | A Copilot Pro (or higher) plan and a fine-grained token with "Copilot Requests: Read". Switching to Claude needs an Anthropic API key, see [WORKFLOWS.md](WORKFLOWS.md#engine-and-models) |
| Slack app (bot token), or an incoming webhook | Where CI/deploy/perf/digest/agent notifications land; with a bot token, also a channel per spec for the agent's questions | A Slack workspace you can add an app to |
| Notion | The roadmap: what to build, in what order, and its status | A Notion workspace where you can create an internal integration |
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
# Requires uv: https://docs.astral.sh/uv/ . Pin a release; v1.5.1 is tested.
uv tool install specify-cli --from git+https://github.com/github/spec-kit.git@v1.5.1

specify init --here --integration claude --script sh
```

**Expect:** new files under `.claude/skills/speckit-*/SKILL.md`, `.specify/`
(scripts, templates, `memory/constitution.md`), and Spec Kit's own versions of
`.specify/templates/*.md` replacing this template's placeholders. Commit them.
The agents read these committed files, so the Actions runner needs no
`specify` install.

- Spec Kit releases before 1.0 used `--ai claude` and wrote
  `.claude/commands/speckit.*.md` instead. The agents accept either layout.
- **Windows:** if `specify.exe` is blocked ("An Application Control policy has
  blocked this file", from Smart App Control or similar), run the same two
  commands in WSL, or on a Linux runner with `uvx --from
  git+https://github.com/github/spec-kit.git@v1.5.1 specify init --here
  --force --integration claude --script sh --ignore-agent-tools
  --non-interactive` and commit the result.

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

- **Don't skip this.** If `constitution.md` still starts with
  `# [PROJECT_NAME] Constitution`, the agents check specs and plans against
  empty placeholders, so nothing is enforced.
- **Your spec template is replaced.** `specify init` overwrites
  `.specify/templates/spec-template.md`, including this template's UI/UX
  section. The Research Agent's instructions add that section to every
  `spec.md` anyway, so the UX Agent still starts when it should.
- **Who runs what:** you run `specify init` and `/speckit.constitution`; the
  Research Agent runs specify, clarify, plan, tasks (and checklist); the Dev
  Agent runs analyze and implement. See
  [README, Spec Kit commands by agent](../README.md#spec-kit-commands-by-agent).

## 5. Connect Slack

**Recommended: a bot token.** Create the Slack app once per workspace (scopes
and steps in the README,
[Setting up the Slack app](../README.md#setting-up-the-slack-app)). Reuse it for
every app made from this template. Then, for this project:

1. Create the home channel, for example `#shop`, and run `/invite @Spec Bot` in it.
2. Copy the channel ID (channel name → **⋮ → Copy ID**).
3. Pick a short prefix for this app's spec channels, for example `shop`.

**Expect:** an `xoxb-…` token, a `C…` channel ID and a prefix, set in step 6.
With these, the Research Agent's questions get a channel per spec
(`#shop-spec-12-…`) once the GitHub App is set up.

**Simplest: an incoming webhook.** Add an
[Incoming Webhook](https://api.slack.com/messaging/webhooks) to the project
channel and copy its URL (`https://hooks.slack.com/services/…`). It can only
post to that one channel, so there are no per-spec channels.

## 6. Set secrets, the approval environment and the GitHub App

Every key is listed in [`.env.example`](../.env.example). Workflows read repo
secrets, not `.env`.

The agents need one AI secret: a fine-grained token (Settings → Developer
settings → Fine-grained tokens) whose resource owner is your user account,
with the account permission **Copilot Requests: Read**. Its owner's Copilot
plan pays for the runs.

```bash
gh secret set COPILOT_GITHUB_TOKEN
```

Slack, with a bot token (step 5):

```bash
gh secret set SLACK_BOT_TOKEN
```

```bash
gh variable set SLACK_HOME_CHANNEL --body "C0123HOME"
```

```bash
gh variable set SLACK_APP_PREFIX --body "shop"
```

```bash
gh variable set SLACK_USER_MAP --body '{"your-github-login":"U0123ABC"}'
```

Or with a webhook only:

```bash
gh secret set SLACK_WEBHOOK_URL
```

- **Organizations:** in an org-owned repo with centrally billed Copilot, you
  can drop the token: add `copilot-requests: write` to each agent's
  `permissions:` and recompile. This does not work in personal repos.
- **Protect `main`:** Settings → Rules → Rulesets → New branch ruleset on the
  default branch: **Require a pull request before merging** with 1 required
  approval, and **Require status checks to pass** (CI, Security scan). Agents
  cannot approve PRs, so every merge stays a human decision.
- **Labels and design guideline:** run the **Setup labels** workflow once. If
  the repo has no `DESIGN.md`, it also opens a "Choose a design guideline"
  issue: answer it and add `needs-ux` so the UX Agent writes `DESIGN.md` and
  `PRODUCT.md` (every UI is built with shadcn/ui, styled by `DESIGN.md`).
- **Start the UX Agent automatically (optional):** a label added by a
  workflow's own token can't start another workflow. To have `needs-ux` added
  when a spec that needs UI merges, create a fine-grained token (this repo
  only, **Issues: Read and write**) as a maintainer and run
  `gh secret set AGENT_TRIGGER_TOKEN`. Without it you get a comment and a Slack
  message asking you to add the label.
- **Skills:** nothing to set. Each agent run installs the skills pinned in
  `.claude/skills.lock.json`. For the weekly **Skills update** PR, allow
  Actions to create pull requests (Settings → Actions → General → Workflow
  permissions). Locally: `python3 .github/scripts/skills.py install`.
- **GitHub App (before leaving staged mode):** PRs opened with the default
  `GITHUB_TOKEN` do not trigger CI, the Review Agent or Slack messages. Create
  an App (Contents, Pull requests, Issues: read and write), install it on this
  repo, set the variable `AGENT_APP_CLIENT_ID` and secret
  `AGENT_APP_PRIVATE_KEY`, uncomment `github-app:` in the Research, UX,
  Dev, Fix and UI workflows and `bots:` in the Review workflow, then
  recompile. What each credential does: [README, Credentials: who does
  what](../README.md#credentials-who-does-what).
- Turn on secret scanning with push protection, and rotate keys every 90 days.

## 7. Connect the Notion roadmap

Follow [NOTION_SETUP.md](NOTION_SETUP.md) to create the roadmap and an
integration that can read and update it. Then:

```bash
gh secret set NOTION_TOKEN
```

```bash
gh variable set NOTION_DATA_SOURCE_ID --body "<data source ID>"
```

```bash
gh workflow run notion-roadmap.yml -f task=check
```

**Expect:** a green run. A red one names each missing field or status.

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

The complete test plan, level by level, is in
[TESTING_WORKFLOWS.md](TESTING_WORKFLOWS.md). The stages below are in
[LABELS.md](LABELS.md).

1. Open a **Feature request** issue (labeled `needs-spec` automatically).
   **Expect:** the Research Agent runs and shows previews in the run summary;
   nothing is written while `staged: true`.
2. Check the run with `gh aw logs` and `gh aw audit <run-id>`.
3. When the previews look right, set up the GitHub App (step 6), remove
   `staged: true` from one workflow at a time, recompile and commit.
4. Re-add `needs-spec`. **Expect:** a draft `spec:` PR and a Slack message.
   If you open a deliberately vague issue instead, **expect** a
   `#<prefix>-spec-<n>-…` channel with one message per question. Answer in the
   threads, reply `done`, and within ~10 minutes the answers appear on the
   issue and the Research Agent runs again.
5. Merge it and label the issue `spec-approved`. **Expect:** a draft `feat:`
   PR, CI, and a review comment.
6. Dispatch `perf.yml` and `project-digest.yml` once to check Slack.

## Not included, by design

- The Slack app and the home channel are created by hand (step 5). Spec
  channels are then created and archived by `spec-slack.yml`.
- The Notion roadmap and its integration are not created for you — step 7 is
  manual, once, per project.
- CodeRabbit's GitHub App isn't installed for you — step 8 requires an
  OAuth-style grant only you can authorize, and its Slack connection lives
  in CodeRabbit's own dashboard, not in this repo.
- No Copier CLI wiring for "ask questions, generate a stack-specific
  variant" — see the suggested build order in the original research doc
  (`docs/ARCHITECTURE.md`'s design notes): extract this template into a
  Copier template only after the loop has proven itself on one real project.
