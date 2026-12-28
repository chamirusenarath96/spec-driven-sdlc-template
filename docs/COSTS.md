# What it costs

The agents now run as Claude Code routines on your Claude plan. Until December 2026
they ran in GitHub Actions on GitHub Copilot. This page keeps what those runs cost,
and compares the two.

## What the GitHub agents cost

Measured from the run logs of this repository's agent workflows. They were billed
in Copilot AI credits (1 credit = $0.01) to the owner of the Copilot token, and each
run also used GitHub Actions minutes.

| Date | Agent | Task | Agent | Safety scan | Total |
|---|---|---|---|---|---|
| Before 2026-12-25 | Research | Small command-line tool, 15 tests | 29 | Not recorded | 29+ ($0.29+) |
| Before 2026-12-25 | Dev | The same tool | 24 | Not recorded | 24+ ($0.24+) |
| Before 2026-12-25 | Review | The same tool | 1 | None | 1 ($0.01) |
| 2026-12-25 | Research | Greeting command, one short issue | 56 | 25 | **81 ($0.81)** |
| 2026-12-26 | Dev | Stopped at once: there was no spec to build | 15 | 18 | **33 ($0.33)** |
| 2026-12-26 | Research | The same greeting command, after savings changes | 39 | 23 | **62 ($0.62)** |

What that meant:

- **About $1 to $1.50 for a small feature**, from issue to reviewed pull request.
  UX, Fix and the larger builds were never measured; they cost more.
- **A run that does nothing still cost $0.33**: every agent run was followed by a
  safety scan of 18 to 25 credits.
- **What the agent read cost more than what it wrote.** Of the 56 agent credits of
  the run of 2026-12-25, 48% was reading instructions and files, 34% writing, 17%
  re-reading earlier text.
- **On top of the credits:** a Copilot plan (Copilot Pro included 1,500 credits a
  month), and in a private repository the Actions minutes. Every workflow run counted,
  each job rounded up to a whole minute: CI and the security scan on every push, the
  roadmap workflow on every label change, and a Slack sync every 10 minutes while a
  question was open.

## What a routine costs

A routine run is a Claude Code session in the cloud, and it uses your Claude plan's
usage the same way as a session you start yourself
([Anthropic](https://code.claude.com/docs/en/routines)). There is no price per run,
no second subscription, and no runner minutes: the cloud machine is included.

- **A run that finds nothing to do** reads the rules, checks the board and stops.
  It uses a little usage, not nothing. The seven routines have 5 daily and 2 weekly
  runs: about 160 short runs a month.
- **A run that works** uses about what the same task uses in a chat: a spec, a build
  or a review of that size.
- **When you reach your plan's limit**, runs wait or fail until it resets. Heavy
  months need a bigger plan, or fewer daily runs (make a schedule weekly).

## The same work, side by side

| | GitHub agents (before) | Claude routines (now) |
|---|---|---|
| What you pay for | A Copilot plan, plus credits beyond it, plus Actions minutes in a private repo | Your Claude plan |
| A small feature, issue to reviewed PR | About $1 to $1.50 in credits, measured | Part of your plan's usage; no extra charge |
| A run with nothing to do | $0.33, measured | A small part of your plan's usage |
| CI, scans, label bookkeeping | Actions minutes for each run, private repo | Done inside the routines; no minutes |
| When it runs out | Runs fail until the 1st of the month, or you set an overage budget | Runs wait until the usage window resets, or extra usage if your organisation allows it |
| Seeing the cost | A cost report workflow read it from the run logs | claude.ai → Settings → Usage |

So with a Claude plan you already pay for, the marginal cost of the agents is the
usage they take from it, where on GitHub every run had a price. The trade-off: usage
is shared with your own Claude Code sessions, and a busy month on agents leaves less
for you.

Prices of the plans change; check [GitHub Copilot](https://github.com/features/copilot/plans)
and [Claude](https://claude.com/pricing) for the current ones.

## Spending less

- **Write a clear idea.** Each round of questions is another run.
- **Skip the agents for small things.** A typo or a one-line fix needs no spec: do it
  in a chat or by hand.
- **Fewer empty runs.** A routine whose work comes from events (Review, Security,
  Fix, Writer) can drop its schedule, or run weekly; the daily run only catches missed
  events.
- **Lessons stay short.** Every run reads [LESSONS.md](LESSONS.md): at most 5,000
  characters, so a small part of what a run reads anyway.
