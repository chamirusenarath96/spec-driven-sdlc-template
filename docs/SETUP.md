# Setup

Run through this once, in order, after **Use this template**. Each step says what
you should see when it worked; if you don't, fix it before you go on.

## What you need

| Tool or account | For | Needed |
|---|---|---|
| A GitHub repository from this template | Code, issues, pull requests, the board | Yes |
| [`gh`](https://cli.github.com/), signed in (`gh auth login`) | Setting up the board | Yes |
| Python 3 | `scripts/board.py`, `scripts/skills.py` | Yes |
| A Claude plan with Claude Code (Pro or higher) | The routines and your chats: every agent | Yes |
| The Claude GitHub App on the repository | Routines that start on GitHub events | Yes |
| Node 22 | The starter app and its checks | With the starter |
| [Vercel](https://vercel.com), [Sentry](https://sentry.io), Slack | Preview sites, production errors, questions in Slack | Optional |
| [CodeRabbit](https://coderabbit.ai) | A second, general review on every PR | Optional |

There is no GitHub Actions workflow and no Copilot token: the agents are Claude Code
routines ([ROUTINES.md](ROUTINES.md)).

## 1. Clone

```bash
gh repo clone <you>/<new-repo-name>
cd <new-repo-name>
```

## 2. Start your app

**With the starter** (Next.js, TypeScript, Tailwind and shadcn/ui, with tests that
pass):

```bash
bash scripts/use-starter.sh nextjs
```

It moves the app from `starters/nextjs` to the repository root and overwrites
nothing. Try it with `npm ci && npm run dev`, then commit.

**With another JavaScript stack:** delete `starters/` and give your `package.json`
the commands `lint`, `typecheck`, `test` and `build`; the test command also writes
its results to a file ([TESTING.md](TESTING.md)). **With another language:** delete
`starters/` and change `scripts/app-checks.sh` to run your checks.

Describe your stack in `docs/ARCHITECTURE.md`.

**Expect:** `bash scripts/app-checks.sh run .` runs lint, types, tests and build and
prints the results. The Dev, Review and Fix routines run the same command.

## 3. Make the project rules yours

[Spec Kit](https://github.com/github/spec-kit) is already in this repository: its
commands in `.claude/skills/speckit-*/`, its templates in `.specify/`. The project
rules are in [`.specify/memory/constitution.md`](../.specify/memory/constitution.md):
spec before code, people decide, tests prove it, safe and private by default, simple
and in scope. Read them once and change what doesn't fit, in Claude Code:

```
/speckit.constitution <what to add, change or remove>
```

Commit the change through a pull request.

## 4. Create the board

```bash
gh auth refresh -s project
python3 scripts/board.py setup --owner YOUR_GITHUB_LOGIN
```

**Expect:** "The board is ready.", a new GitHub Project with the stages and fields of
[PROJECT.md](PROJECT.md), the labels the agents use, and `.claude/project.json` with
the board's number. Commit that file.

Then, on the board: **⋯ → Workflows → Auto-add to project**, filter `is:issue
label:bug`, so bug reports land on it. These are GitHub's own board workflows, not
GitHub Actions.

## 5. Create the routines

Follow [ROUTINES.md, Create the routines](ROUTINES.md#create-the-routines): the
Claude GitHub App, a cloud environment with `scripts/cloud-setup.sh` and a `GH_TOKEN`
secret, and one routine per file in `.claude/routines/`.

**Expect:** **Run now** on the `research` routine stops within a minute with
"Nothing to take in Ready for spec".

## 6. Protect `main`

Settings → Rules → Rulesets: on `main`, require a pull request with one approval.
Agents can't approve, so every merge stays with a person. Also require that the
branch is up to date, if you like; there are no required status checks, because no
CI runs on GitHub.

Turn on **Dependabot alerts** and **Dependabot security updates** under Settings →
Advanced Security, and **Private vulnerability reporting**, which the Bug form points
to. Dependabot works on GitHub's side, also in private repositories; the Security
routine reads its alerts weekly.

## 7. Try it end to end

1. On the board, add an item: "Say hello on the start page". Move it to `Ready for
   spec`.
2. Run the `research` routine now (or wait for the morning). **Expect:** an issue, a
   `spec:` pull request, and the item in `Spec in review`.
3. Merge the spec pull request. **Expect:** the `dev` routine starts within minutes,
   the item goes to `Building`, then a draft `feat:` pull request in `In review`, with
   a review and a security comment.
4. Merge it. **Expect:** the issue closes, and the next morning the item is `Live`.

## Optional

### Preview sites (Vercel)

Sign in at [vercel.com](https://vercel.com) with GitHub and import this repository.
Every pull request gets a preview link from Vercel's own GitHub App; no key goes into
this repository.

### Production errors (Sentry)

Connect Sentry as a connector in your Claude account and turn it on for the
`research` routine. Each morning it adds new errors to the board as `Idea` items with
**Type: Bug**, without private data. A person decides which to fix.

### Questions in Slack

Connect Slack in your Claude account, turn it on for the routines, and name the
channel in [PROJECT.md](PROJECT.md#questions-from-the-agents). Questions are still
asked on GitHub first; Slack only points to them.

### CodeRabbit

`.coderabbit.yaml` is committed and set up to complement the Review Agent. Install
its GitHub App at [coderabbit.ai](https://coderabbit.ai). More:
[CODE_REVIEW.md](CODE_REVIEW.md).

## Not included

- The board, the routines and the cloud environment live in your accounts, so a
  template can't create them; steps 4 and 5 do, once.
- No GitHub Actions. If you want a check on GitHub itself (for example for pull
  requests from people outside the agents), add a workflow that runs
  `bash scripts/app-checks.sh run .`; it costs Actions minutes in a private
  repository.
