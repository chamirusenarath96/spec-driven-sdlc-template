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

## 2. Start your app

**With the starter** (Next.js, TypeScript, Tailwind and shadcn/ui, with tests that
pass). In your clone:

```bash
bash .github/scripts/use-starter.sh nextjs
```

It moves the app from `starters/nextjs` to the repo root and overwrites nothing.
Try it with `npm ci && npm run dev`, then commit.

**With another JavaScript stack:** delete `starters/` and give your
`package.json` the commands `lint`, `typecheck`, `test` and `build`. The test
command also writes its results to a file: see [TESTING.md](TESTING.md).

**With another language:** delete `starters/` and replace the step "Lint, types,
tests and build" in `ci.yml`.

Then describe your stack in `docs/ARCHITECTURE.md`, under "What this template does
not decide for you".

**Expect:** the `test` check on a pull request fails if lint, types, a test or
the build is broken. Without an app it passes with the notice "No app yet".
With the starter, the check `browser` also opens the app in a browser and shows
pictures in a comment: [TESTING.md](TESTING.md#browser-tests). It doesn't have to
pass before merging unless you add it to the required checks. The same goes for
`bug-proof`, which checks that a bug fix has a real test:
[TESTING.md](TESTING.md#bug-fixes).

**Security reports:** the Bug form sends people to GitHub's private reporting. Turn it
on under **Settings → Advanced Security → Private vulnerability reporting**.

### Preview sites and deployment (Vercel, optional)

1. Sign in at [vercel.com](https://vercel.com) with GitHub, choose **Add New →
   Project** and import this repo. No key goes into GitHub.
2. Open a pull request. **Expect:** a link to a site with that change, and a new
   production version after each merge to `main`.
3. `deploy.yml` sends each production result to Slack and files a `P1` issue when
   one fails. Without Vercel it never runs.

The free plan is for personal, non-commercial projects. A commercial project needs
a paid plan or another host; for another host, replace `deploy.yml`.

**To undo a bad deployment:** in Vercel, open the project and choose **Instant
Rollback**. The site is back in seconds. Then revert the pull request, so that the
next merge doesn't bring the problem back.

### Errors of the live app (Sentry, optional)

A new error in the live app opens one issue: an `idea` with `bug` and
`production-error`, so nothing starts by itself. If the error happens again, the
numbers in that issue change. If it comes back after the fix, the same issue opens
again. Without these settings the app sends nothing and the workflow does nothing.

1. Create an account at [sentry.io](https://sentry.io). **Choose where the data is
   stored, US or EU, now:** it can't be changed later.
2. Create a project for **Next.js** and skip its installation steps. The starter
   already has them, with less data collected.
3. In the project's security settings, turn on **Prevent Storing of IP Addresses**.
4. In Vercel, set `NEXT_PUBLIC_SENTRY_DSN` to the project's DSN, **for Production
   only**, and deploy again. With another host, also set `SENTRY_ENVIRONMENT` to
   `production` when it builds the app.
5. In Sentry, create an internal integration (**Settings → Integrations → Custom
   Integrations**) with the permission **Issue & Event: Read** and nothing else. Then:

   ```bash
   gh secret set SENTRY_AUTH_TOKEN        # its token
   gh variable set SENTRY_ORG --body my-org
   gh variable set SENTRY_PROJECT --body my-project
   gh variable set SENTRY_URL --body https://de.sentry.io   # only for the EU
   ```

6. Run **Setup labels**, then **Production errors** from the Actions tab.
   **Expect:** a green run that says "0 new". It then runs every 6 hours.

**Cost:** the free plan has one user and 5,000 errors a month and keeps them for 30
days. It may not be enough: Sentry's [pricing page](https://sentry.io/pricing/) lists
the API, which the workflow needs, from the Team plan on ($29 a month in December
2026). If the run says that Sentry refused a new key, this is the likely reason. The
app's reports and Sentry's own emails still work.

**What is stored, at Sentry:** the kind of error, its message, the code lines it went
through, the route such as `/orders/[id]`, and the time. The app sends no IP address,
cookie, form content or name, and doesn't record screens. **A message can still quote
what somebody typed**, so don't put personal data in your own error messages. Issues
never contain the message.

- **To delete data:** delete the error in Sentry, or the whole project.
- **Privacy notice:** a service that sees errors of your visitors may have to be named
  there. Check what applies to you.
- **For an alert within minutes**, use Sentry's emails. The issue can be 6 hours late.
- **To turn it off:** remove `NEXT_PUBLIC_SENTRY_DSN` and `SENTRY_AUTH_TOKEN` and the
  three variables, then delete the project in Sentry.

Browser errors show the compressed code, because no source code is uploaded. Errors in
the edge runtime are not reported. **Another stack** can report to the same service with
Sentry's guide for it; the workflow reads the routes only from a Next.js `app` folder and
otherwise writes "Unknown place".

`perf.yml` still has a `TODO` step: replace it with your own benchmark when you
have something to measure.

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

## 4. Review the project rules (Spec Kit)

[Spec Kit](https://github.com/github/spec-kit) v1.5.1 is already in this repo:
its commands in `.claude/skills/speckit-*/`, its templates and scripts in
`.specify/`. The agents read these files, so the runner installs nothing.

The project rules are in
[`.specify/memory/constitution.md`](../.specify/memory/constitution.md): spec
before code, people decide, tests prove it, safe and private by default, simple
and in scope. Every spec, plan and build is checked against them.

**What to do:** read them once and make them yours: the project's name, its
stack, and any rule that is missing or too strict. In Claude Code:

```
/speckit.constitution <what to add, change or remove>
```

Commit the change through a pull request.

- **Who runs what:** the Research Agent runs specify, clarify, plan, tasks (and
  checklist); the Dev Agent runs analyze and implement. See
  [README, Spec Kit commands by agent](../README.md#spec-kit-commands-by-agent).
- **The agents don't run Spec Kit's scripts.** Their shell doesn't allow it; the
  workflows tell them where the files are instead.
- **UI/UX section:** Spec Kit's spec template has none. The Research Agent adds it
  to every `spec.md`, so the UX Agent still starts when it should.

**To upgrade Spec Kit** (needs [uv](https://docs.astral.sh/uv/)), pick a release,
run both commands and review the diff in a pull request:

```bash
uv tool install --force specify-cli --from git+https://github.com/github/spec-kit.git@v1.5.1
```

```bash
specify init --here --force --integration claude --script sh
```

Check that `constitution.md` still holds your rules afterwards. On Windows, if
`specify.exe` is blocked by an Application Control policy, run them in WSL.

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

## 7. Set up the roadmap

The roadmap is this repo's issues, so there is nothing to connect. If you work
in more than one stream, name them and run **Setup labels** again:

```bash
gh variable set ROADMAP_STREAMS --body "app, website"
```

```bash
gh workflow run setup-labels.yml
```

**Expect:** labels such as `stream: app` and `priority: high`. The rules, the
optional Projects board and how to move an existing roadmap are in
[ROADMAP.md](ROADMAP.md).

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

Then open **Settings → Advanced Security** and turn on **Dependabot alerts** and
**Dependabot security updates**. The weekly updates in `.github/dependabot.yml`
work without this; the setting adds a PR as soon as a security fix is out.
**Expect:** update PRs titled `chore: …` within a week. See
[Dependency updates](WORKFLOWS.md#dependency-updates-dependabot).

## 10. Smoke-test the pipeline (staged)

The complete test plan, level by level, is in
[TESTING_WORKFLOWS.md](TESTING_WORKFLOWS.md). The stages below are in
[LABELS.md](LABELS.md).

1. Open a **Feature request** issue (labeled `idea`) and add `ready-for-spec`.
   **Expect:** the Research Agent runs and shows previews in the run summary;
   nothing is written while `staged: true`.
2. Check the run with `gh aw logs` and `gh aw audit <run-id>`.
3. When the previews look right, set up the GitHub App (step 6), remove
   `staged: true` from one workflow at a time, recompile and commit.
4. Add `ready-for-spec` again. **Expect:** a draft `spec:` PR and a Slack message.
   If you open a deliberately vague issue instead, **expect** a
   `#<prefix>-spec-<n>-…` channel with one message per question. Answer in the
   threads, reply `done`, and within ~10 minutes the answers appear on the
   issue and the Research Agent runs again.
5. Merge it, which approves the spec. **Expect:** the label `being-built`, a draft `feat:`
   PR, CI, and a review comment.
6. Dispatch `perf.yml` and `project-digest.yml` once to check Slack.

## Not included, by design

- The Slack app and the home channel are created by hand (step 5). Spec
  channels are then created and archived by `spec-slack.yml`.
- The GitHub Projects board is not created for you: it is optional, and only a
  view (see [ROADMAP.md](ROADMAP.md#a-board-to-look-at-github-projects)).
- CodeRabbit's GitHub App isn't installed for you — step 8 requires an
  OAuth-style grant only you can authorize, and its Slack connection lives
  in CodeRabbit's own dashboard, not in this repo.
- No Copier CLI wiring for "ask questions, generate a stack-specific
  variant" — see the suggested build order in the original research doc
  (`docs/ARCHITECTURE.md`'s design notes): extract this template into a
  Copier template only after the loop has proven itself on one real project.
