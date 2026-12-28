# Project rules

A template for a spec-driven workflow run by agents: an idea on the project board
becomes a spec, an approved spec becomes code, and people approve and merge.

## The board

- The roadmap is a GitHub Project. One item is one piece of work; its **Status** is
  its stage, and the only stage that counts. Details: [docs/PROJECT.md](docs/PROJECT.md).
- Read and move items with `python3 scripts/board.py` (`items`, `pick`, `find`,
  `set`, `to-issue`, `add`). Don't edit the board another way.
- **Only a person moves an item to `Ready for spec`, and only a person approves and
  merges pull requests.** Never do either on your own.
- A spec is approved once: its pull request is merged. Don't ask for a second approval.
- An item with **Who: A person** is not for any agent.
- When you need an answer, ask on the item ("Question for you") and set **Waiting**.
- Before adding an item, look for one that already covers it and update that.
- If this repo is public, its issues and board are too: no personal data, budgets,
  secrets or open security problems.
- Notion is for documentation only: decisions, metrics, setup steps, research.

## Agents in a chat

The agents in `.claude/agents/` also work in a Claude Code session. When a person
asks for one of these, hand it to that agent by name instead of doing it yourself:

| The person asks | Agent |
|---|---|
| Designs for an item, a design changed, "Use B", or an item with **Needs design** | `designer` |
| "Review this page", or a look for a project without `DESIGN.md` | `designer` |
| A spec for an idea or an issue | `research-agent` |
| Build an approved spec | `dev-agent` |
| Review a branch or a PR against its spec | `review-agent` |
| A security look at a PR or a branch | `security-agent` |
| Fix review comments or failed checks on a PR | `fix-agent` |
| Write, update, shorten or check documentation, release notes, a README | `writer` |
| A big idea split into items | `/split-idea` |

The same agents run as Claude Code routines, one file each in `.claude/routines/`:
[docs/ROUTINES.md](docs/ROUTINES.md). Don't start a routine's work from a chat by
moving a board item a person must move.

## Working here

- Specs live in `specs/NNN-slug/` and change through a pull request.
- Designs chosen before a spec live in `docs/design/<issue>-<slug>/`: see
  [docs/design/README.md](docs/design/README.md).
- An item with **Type: Bug** gets one page, from `.specify/templates/bug-template.md`,
  and a fix with a test that fails without it.
- The project rules are in
  [.specify/memory/constitution.md](.specify/memory/constitution.md). They win over
  every other document. Change them only through a pull request.
- Before you build or review, read [docs/LESSONS.md](docs/LESSONS.md): corrections from
  earlier reviews. `.specify/memory/constitution.md` wins over it. Never add to it while
  you build, review or fix: a person runs `/lessons` for that.
- There is no CI. Run the checks yourself before you call something done:
  `bash scripts/app-checks.sh run <app>` for app code (`starters/nextjs` until a
  project has its own), and after changing a script, the tests next to it:
  `python3 scripts/test-board.py`, `python3 scripts/test-skills.py`,
  `bash scripts/test-app-checks.sh`, `test-bug-path.sh`, `test-lessons.sh`,
  `test-ux-needed.sh`. The shell tests need `jq`.
- A routine's instructions are in `.claude/routines/`; its persona in `.claude/agents/`.
  Change both through a pull request; the routine uses the new text on its next run.
- Third-party skills are pinned in `.claude/skills.lock.json` and installed with
  `python3 scripts/skills.py install`. Read every included file before you add one.
- Diagrams are Mermaid in the Markdown.
