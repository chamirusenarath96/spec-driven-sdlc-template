# Cost per run

What each agent run really cost, measured from run logs. 1 AI credit = $0.01,
billed to the Copilot plan of whoever owns `COPILOT_GITHUB_TOKEN`. The limits per
run and per day are in the README, [What it costs](../README.md#what-it-costs).

## Measured runs

| Date | Agent | Task | Agent | Safety scan | Total |
|---|---|---|---|---|---|
| Before 2026-12-25 | Research | Small command-line tool, 15 tests | 29 | Not recorded | 29+ ($0.29+) |
| Before 2026-12-25 | Dev | The same tool | 24 | Not recorded | 24+ ($0.24+) |
| Before 2026-12-25 | Review | The same tool | 1 | None | 1 ($0.01) |
| 2026-12-25 | Research | Greeting command, one short issue | 56 | 25 | **81 ($0.81)** |
| 2026-12-26 | Dev | Stopped at once: there was no spec to build | 15 | 18 | **33 ($0.33)** |
| 2026-12-26 | Research | The same greeting command, after the savings changes | 39 | 23 | **62 ($0.62)** |

The Dev run that stopped shows the least a run costs, even when it does nothing.
`roadmap.yml` now asks you first when an item has no spec.

UX, Fix and UI runs have not been measured yet. These are single runs, so expect
yours to differ: a longer issue, a bigger codebase or another round of questions
costs more.

A one-page bug spec ([short path](ROADMAP.md#bugs-take-a-short-path)) has not been
measured either. It writes less, but the agent still reads its instructions and the
code, so expect less than a full spec, not nearly nothing.

The run of 2026-12-25 wrote all its files twice and lost a few steps on a failed
comment. With both fixed and fewer tools loaded, the same task cost 23% less.

## Where the credits go

The 56 agent credits of the run of 2026-12-25, split by what was billed:

| Part | Credits | Share |
|---|---|---|
| Reading new text: instructions, tools, project files | 27 | 48% |
| Writing: the spec, plan, tasks and the agent's own notes | 19 | 34% |
| Re-reading earlier text at each step | 10 | 17% |

So the instructions and files an agent reads cost more than what it writes.

## Lessons

Five agents read [LESSONS.md](LESSONS.md) in each run. The full list has at most 5,000
characters, roughly 1,250 to 1,700 tokens, which is little next to what a run reads
anyway. The empty list costs almost nothing. Finding lessons with `/lessons` uses your
Claude plan, not credits.

## Automatic fixes

Off by default. When [turned on](AGENTS.md#automatic-fixes), this is the most a pull
request can cost:

| | Credits per attempt | With 2 attempts |
|---|---|---|
| Limit of the Fix Agent | 150 ($1.50) | 300 ($3) |
| Limit of the safety scan | 400 ($4) | 800 ($8) |
| **The most it can cost** | **550 ($5.50)** | **1,100 ($11)** |

The scan used 18 to 25 credits in every run measured so far. The Fix Agent also has a
limit of 400 credits a day for all pull requests together.

## The cost report

[`cost-report.yml`](../.github/workflows/cost-report.yml) reads the credits from
the run logs. It uses no AI credits.

| When | What you get |
|---|---|
| An agent run ends | One comment on its roadmap issue: every run with its cost, and the total |
| The 1st of each month | The issue "Cost and progress report": last month's total, split by agent and by item, what went live and what is open. A short version goes to Slack |

**Turn it on or off.** A private repo reports by default. In a public repo
everyone can read your issues, so nothing is posted until you allow it:

```bash
gh variable set COST_REPORT --body on
```

`off` stops it in a private repo too. Old comments stay.

**Make a month again,** which also repairs cost comments that were missed:

```bash
gh workflow run cost-report.yml -f month=2026-12
```

**Good to know:**

- "unknown" means the log didn't give one clear number, or GitHub has deleted it
  (after 90 days by default). It is never counted as 0.
- "Not linked to an item" means the run started from a pull request that names no
  item, or more than one.
- Dollars are the list price, $0.01 a credit. Your Copilot plan may already
  include them.
- Only the agents in this repo are counted, not Copilot or Claude used elsewhere.

## See the cost of a run yourself

- **On GitHub:** open the run in the Actions tab. The summary shows AI credits for
  the agent. The safety scan is the `detection` job: search its log for
  `AI Credits`. Add the two.
- **In a terminal:** `gh aw logs` lists runs with their cost, and
  `gh aw audit <run-id>` explains one.
- **For the month:** GitHub → Settings → Billing → Copilot usage.

Add a row to the table when you measure a new kind of run.
