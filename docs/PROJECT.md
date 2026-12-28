# The project board

The roadmap is a **GitHub Project** (the board). One item is one piece of work,
and its **Status** is its stage: the only stage that counts. Ideas start as draft
items on the board; the Research Agent writes the spec and turns the item into a
GitHub issue. Everything after that happens in issues and pull requests.

The agents read and move items with [`scripts/board.py`](../scripts/board.py), so
the rules below are code, with tests.

> A board on a **public** repository's owner can be public too, and its issues
> are public. Keep budgets, personal data and open security problems off it.

## How an idea becomes a feature

```mermaid
flowchart LR
    I["Idea<br/>(a draft item)"] -- "you" --> R["Ready for spec"]
    R -- "Research, daily" --> W["Writing spec"]
    W --> S["Spec in review"]
    S -- "you merge the spec PR" --> D["Designing"]
    S -- "you merge, no screens" --> B["Ready to build"]
    D -- "you merge the ux PR" --> B
    B -- "Dev" --> G["Building"]
    G --> V["In review"]
    V -- "you merge the build PR" --> L["Live"]

    classDef you fill:#fbe3ee,stroke:#c2185b,color:#000
    class R,L you
```

1. **You add an idea** to the board: **+ Add item**, a title and a few lines on what
   is needed and why. Fill in the fields below that apply. It stays in `Idea`, and no
   agent touches it.
2. **You decide** by moving it to `Ready for spec`. Only a person does that.
3. **The Research Agent** takes one item each morning, writes the spec in
   `specs/NNN-slug/`, turns the draft into an issue (with more issues if the spec has
   parts that can ship on their own), and opens the spec pull request.
4. **You approve the spec once,** by merging its pull request. That starts the UX
   Agent if it has screens, else the Dev Agent.
5. **The Dev Agent** builds it, test first, and opens a draft pull request. The
   Review and Security Agents check it; the Fix Agent repairs what they or you flag.
6. **You merge** the build. The issue closes and the item is `Live`.

How each agent is started: [ROUTINES.md](ROUTINES.md).

## Status

| Status | Means | Moved there by |
|---|---|---|
| `Idea` | Written down, not decided | You, `/split-idea`, or the Research routine for a production error |
| `Ready for spec` | Write the spec | **Only you** |
| `Writing spec` | The Research Agent is on it, or waits for your answer | Research |
| `Spec in review` | The spec pull request waits for you | Research |
| `Designing` | The UX Agent designs the screens, or its pull request waits for you | UX, Research |
| `Ready to build` | Approved, designed if it needed it | Dev, UX, Research |
| `Building` | The Dev Agent is on it, or waits for your answer | Dev |
| `In review` | The build pull request waits for you | Dev |
| `Live` | Merged | Research (daily) |
| `Dropped` | Not doing it | You |

**You approve twice:** moving an item to `Ready for spec`, and merging pull requests.
Merging a spec, design or build pull request is what moves the item on.

## Fields

| Field | Values | What it changes |
|---|---|---|
| **Type** | Feature, Bug | A bug gets a one-page spec and a test that fails without the fix |
| **Priority** | High, Normal, Low | Order: high first, then the order on the board |
| **Who** | Agents, A person | **A person**: "agents, leave this alone". No agent takes it, whatever its status |
| **Needs design** | No, Show me designs first | The spec waits until you chose a design with the designer: [design/README.md](design/README.md) |
| **Research first** | No, Yes | The spec starts with `research.md`: options compared, with sources |
| **Security** | No, Yes | A security checklist (OWASP ASVS) in the spec, a test per security criterion, a closer look by the Security Agent |
| **Waiting** | empty, Waiting for you | An agent asked you something. Answer, then clear it. Nothing moves meanwhile |
| **Stream** | text, such as `app` | One spec and one build at a time per stream. Empty: never blocks anything |
| **Needs first** | issue numbers, such as `#12, #15` | Not started before those are `Live` |
| **Spec** | a link | The spec pull request, set by the Research Agent |

## Questions from the agents

An agent that can't go on asks, all questions at once, each with a suggested answer:

- on an **issue**: a comment that starts with **Question for you:**
- on a **draft item**: a section **Question for you** at the end of its text

It sets **Waiting** to `Waiting for you`. Filter the board on that to see what waits
for you. Answer in the comment or the item's text, then **clear Waiting**: the next
run goes on. If a Slack connector is on in your Claude account and you name a channel
here, the agents also post the question there:

- Slack channel for questions: _none_

## Big ideas

An idea too big for one spec: run `/split-idea <what you want in the end>` in a
Claude Code session. It asks at most five questions, shows you a list of 2 to 20
items in order, and once you agree, adds them to the board as `Idea` with **Needs
first** filled in. Move the first to `Ready for spec` when you want it.

## Bugs

Open a **Bug** issue (New issue → Bug). Turn on the board's built-in **Auto-add**
workflow for `label:bug` (the board's ⋯ menu → Workflows; it runs on GitHub's side,
not in GitHub Actions), or add it by hand. It lands in `Idea` with **Type: Bug**; move
it to `Ready for spec` and it takes the short path: [TESTING.md](TESTING.md#bug-fixes).

## Setting it up

Once per repository, in a terminal:

```bash
gh auth refresh -s project
python3 scripts/board.py setup --owner YOUR_GITHUB_LOGIN
```

It creates the board, its Status stages and fields, links it to the repository,
creates the labels the agents use, and writes the board's number to
`.claude/project.json`. Commit that file. `python3 scripts/board.py check` says what
is missing on an existing board.

## Useful views

The board is a GitHub Project, so add views as you like: a board grouped by
**Status**, a table filtered on `waiting:"Waiting for you"`, one grouped by
**Stream**. Views change nothing for the agents; only the fields do.
