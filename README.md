# Spec-Driven, Agent-Run SDLC Template

A GitHub template for a software lifecycle where AI agents write the specs, build
them and review them, and people decide. Ideas live on a **GitHub Project** board.
The agents are **Claude Code routines**: they run on your Claude plan, on a schedule
and when something happens on GitHub. There is no GitHub Actions workflow to pay for.

## How it works

```mermaid
flowchart LR
    IDEA(["Idea<br/>on the board"])
    GO{{"You: Ready for spec"}}
    PLAN["Spec<br/>Research Agent, daily<br/>(designer first, if you ask)"]
    OK{{"You: merge the spec"}}
    DESIGN["Design<br/>UX Agent, if it has screens"]
    BUILD["Build<br/>Dev Agent: tests, then code"]
    CHECK["Check<br/>Review and Security Agents<br/>run the checks and scanners"]
    FIX["Fix<br/>Fix Agent"]
    MERGE{{"You: merge"}}
    LIVE(["Live"])
    DOCS["Docs<br/>Writer"]

    IDEA --> GO --> PLAN --> OK
    OK --> DESIGN --> BUILD
    OK --> BUILD --> CHECK --> MERGE --> LIVE
    CHECK -. "needs-fix" .-> FIX -.-> CHECK
    MERGE -.-> DOCS
    LIVE -. "an error in production<br/>becomes a new idea" .-> IDEA

    classDef you fill:#fbe3ee,stroke:#c2185b,color:#000
    classDef agent fill:#e3f0fb,stroke:#1565c0,color:#000
    classDef state fill:#fff6d5,stroke:#b38f00,color:#000
    class GO,OK,MERGE you
    class PLAN,DESIGN,BUILD,CHECK,FIX,DOCS agent
    class IDEA,LIVE state
```

Pink is you, blue is an agent, yellow is the item on the board. You decide three
times: which idea gets a spec, the spec, and the merge. Agents do the rest, and none
of them approves or merges.

1. **You add an idea** to the board and fill in its fields: priority, whether you want
   designs or research first, whether it touches security, what must go live before it.
2. **You move it to `Ready for spec`.** The next morning the Research Agent writes the
   spec, turns the item into an issue and opens the spec pull request. If something is
   unclear, it asks you on the item and waits.
3. **You merge the spec.** That event starts the UX Agent if there are screens, then
   the Dev Agent, which builds it test first and runs the checks.
4. **The Review and Security Agents** check the pull request against the spec and for
   security problems. Failed checks get the label `needs-fix`, and the Fix Agent repairs
   them.
5. **You merge.** The item is `Live`, and the Writer updates any document the change
   made wrong.

## The pieces

| Piece | Where |
|---|---|
| The board: one item per idea, its Status is its stage | A GitHub Project, set up by [`scripts/board.py`](scripts/board.py): [docs/PROJECT.md](docs/PROJECT.md) |
| Eight agents, one persona each | [`.claude/agents/`](.claude/agents/): [docs/AGENTS.md](docs/AGENTS.md) |
| Seven routines: when each agent runs and what it does | [`.claude/routines/`](.claude/routines/): [docs/ROUTINES.md](docs/ROUTINES.md) |
| Skills the agents read, pinned and vetted | [`.claude/skills.lock.json`](.claude/skills.lock.json), [`.claude/skills/`](.claude/skills/): [docs/AGENTS.md](docs/AGENTS.md#skills-and-standards) |
| Spec Kit: specify, clarify, plan, tasks, analyze, implement | `.claude/skills/speckit-*`, `.specify/`, with [project rules](.specify/memory/constitution.md) every spec is checked against |
| Checks: lint, types, tests, build, browser tests | [`scripts/app-checks.sh`](scripts/app-checks.sh), run by the agents and by you: [docs/TESTING.md](docs/TESTING.md) |
| Security: secrets, code patterns, dependencies, and what no scanner sees | The Security routine with Gitleaks, Semgrep, npm audit and Dependabot alerts |
| A starter app: Next.js, TypeScript, Tailwind, shadcn/ui, with tests | [`starters/nextjs`](starters/nextjs/) |
| Designs to choose from before the spec | The designer, in a chat: [docs/design/README.md](docs/design/README.md) |
| A big idea split into ordered items | `/split-idea` in a chat |
| Review corrections you repeat become rules every agent reads | `/lessons`: [docs/CODE_REVIEW.md](docs/CODE_REVIEW.md#lessons-from-reviews) |
| What it costs, and what the GitHub agents cost before | [docs/COSTS.md](docs/COSTS.md) |

## The agents

| Agent | Runs | Does |
|---|---|---|
| **Research** | Daily | Writes the spec of one item in `Ready for spec`, and its issue |
| **UX** | When a spec with screens is merged | Designs them: `ux.md` and mockups |
| **Dev** | When a spec (or its design) is merged | Builds it, test first, and runs the checks |
| **Review** | When an agent's pull request opens or changes | Runs the checks, reviews against the spec |
| **Security** | On every pull request; weekly | Runs the scanners, reviews the diff, triages alerts |
| **Fix** | When a pull request gets `needs-fix` | Fixes comments and failed checks in one commit |
| **Writer** | When an agent's pull request is merged; weekly | Keeps the documents true |
| **Designer** | When you ask, in a chat | Designs to choose from, page reviews, a new project's look |

Each routine also runs on a schedule, to catch what the events missed. How one
routine's result starts the next, and how to create them: [docs/ROUTINES.md](docs/ROUTINES.md).
Who reads which skill, and what happens when you ask in a chat:
[docs/AGENTS.md](docs/AGENTS.md).

## In a chat

The same agents answer in a Claude Code session on your computer. Ask in plain words;
[`CLAUDE.md`](CLAUDE.md) sends each request to the right agent, and the agent reads
its skills first:

```
Use the designer agent for #12
Write a spec for #14
Review my branch against its spec
Use the security agent on this branch
Update the README for this change
/split-idea an online shop for handmade soap
```

Run `python3 scripts/skills.py install` once so the third-party skills are on your
computer.

## Setup

Once per repository, about half an hour: [docs/SETUP.md](docs/SETUP.md).

1. Start your app: `bash scripts/use-starter.sh nextjs`, or bring your own.
2. Create the board: `python3 scripts/board.py setup --owner YOUR_LOGIN`.
3. Create a cloud environment and the seven routines on claude.ai:
   [docs/ROUTINES.md](docs/ROUTINES.md#create-the-routines).
4. Protect `main`: one approval for every pull request.

## How Spec Kit fits in

```mermaid
flowchart LR
    subgraph SPEC["Research Agent"]
        A["/speckit.specify<br/>spec.md"] --> B["/speckit.clarify<br/>questions to you"]
        B --> C["/speckit.plan<br/>plan.md, research.md"]
        C --> D["/speckit.tasks<br/>tasks.md"]
    end
    D --> M{{"You merge<br/>the spec"}}
    subgraph BUILD["Dev Agent"]
        E["/speckit.analyze<br/>stops on a gap"] --> F["/speckit.implement<br/>tests, then code"]
    end
    M --> E
```

Every spec, plan and build is checked against the project rules in
[`.specify/memory/constitution.md`](.specify/memory/constitution.md).

## What it costs

The routines use your Claude plan like your own Claude Code sessions do: no price per
run, no runner minutes, no second subscription. When these agents ran in GitHub
Actions on Copilot, a small feature cost about **$1 to $1.50** in credits, and a run
that did nothing $0.33, plus Actions minutes in a private repository. The measured
runs and the comparison: [docs/COSTS.md](docs/COSTS.md).

## More

| | |
|---|---|
| Why it is built this way | [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) |
| Tests, browser tests, bug fixes | [docs/TESTING.md](docs/TESTING.md) |
| Reviews, CodeRabbit, lessons | [docs/CODE_REVIEW.md](docs/CODE_REVIEW.md) |
| Contributing to this template | [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md) |
