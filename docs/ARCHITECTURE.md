# Architecture

This repository runs a **spec-driven, agent-run SDLC**: an idea on a GitHub
Project becomes a spec, an approved spec becomes code, and every pull request is
checked against the spec that produced it. Agents do the work as Claude Code
routines; people decide.

```mermaid
flowchart TB
    subgraph GH["GitHub"]
        BOARD["Project board<br/>status of every item"]
        ISS["Issues"]
        PR["Pull requests<br/>specs, designs, code, docs"]
        DEP["Dependabot"]
    end
    subgraph CL["Your Claude account"]
        RT["Routines<br/>schedule + GitHub events"]
        ENV["Cloud environment<br/>gh, jq, gitleaks, semgrep, GH_TOKEN"]
        CHAT["Claude Code on your computer"]
    end
    subgraph REPO["This repository"]
        AG[".claude/agents<br/>personas"]
        RF[".claude/routines<br/>what each routine does"]
        SK[".claude/skills<br/>+ skills.lock.json"]
        SC["scripts/<br/>board.py, app-checks.sh, ..."]
        SPEC[".specify + specs/<br/>Spec Kit"]
    end
    PR -- "events: opened, labelled, merged" --> RT
    RT -- "runs in" --> ENV
    ENV -- "clones" --> REPO
    RT -- "move items" --> BOARD
    RT -- "open, review, comment" --> PR
    CHAT -- "same personas and skills" --> AG
    DEP -- "alerts, read weekly" --> RT
```

## Why these choices

| Decision | Why |
|---|---|
| The roadmap is a GitHub Project, its Status field the stage | Ideas, priorities and dependencies are fields people can see and sort; issues and pull requests are linked from the same items. One script (`scripts/board.py`) holds the rules, with tests, so agents and people read the board the same way. |
| An idea is a draft item until its spec exists | Nobody writes an issue for something not decided. The Research Agent turns the draft into an issue when it writes the spec, so every issue has a spec. |
| Claude Code routines, not GitHub Actions | They run on the Claude plan, with no per-run price and no runner minutes; GitHub Actions agents cost about $1 to $1.50 per small feature in credits, plus minutes in a private repository ([COSTS.md](COSTS.md)). |
| Each routine's instructions are a file in the repository | Routines live in an account, not in git. The saved prompt only points to `.claude/routines/<name>.md`, so a change is reviewed in a pull request and applies on the next run. |
| GitHub events chain the routines | A routine ends by opening or labelling a pull request, and a person merges one; that event starts the next. A daily run catches dropped events and watches the board, which sends no events a routine can use. |
| The checks run inside the routines | No CI to pay for. The Dev Agent runs them before its pull request, the Review Agent again on it, with the same script you run locally. |
| Spec Kit (`specs/NNN-slug/`) | A spec format people and any agent can read without custom tooling. |
| Personas in `.claude/agents/` | One definition per agent, used by its routine and by a chat alike. |
| Skills pinned to a commit and a hash | Third-party instructions are dependencies: vetted on install, updated through a reviewed pull request. |

## What this template does not decide for you

- **The stack.** The starter is Next.js; replace it, and describe yours here.
- **Hosting.** Vercel's GitHub App gives preview sites without any key here.
- **How often agents run.** The schedules in `.claude/routines/` are a start; change
  them to what your plan's usage allows.
