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

## See the cost of a run

- **On GitHub:** open the run in the Actions tab. The summary shows AI credits for
  the agent. The safety scan is the `detection` job: search its log for
  `AI Credits`. Add the two.
- **In a terminal:** `gh aw logs` lists runs with their cost, and
  `gh aw audit <run-id>` explains one.
- **For the month:** GitHub → Settings → Billing → Copilot usage.

Add a row to the table when you measure a new kind of run.
