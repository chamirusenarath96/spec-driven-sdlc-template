# Roadmap

The roadmap lives in this repo: **one GitHub issue is one roadmap item**, and
its labels are its status. The plan, the approvals and the code are in one
place, with no other tool to connect.
[`roadmap.yml`](../.github/workflows/roadmap.yml) keeps the labels right and
starts the agents. It is a plain workflow: no AI, no extra secret.

> On a **public** repo everyone can read the issues. Keep budgets, personal
> data and open security problems out of them.

## Status

Each item has exactly one of these labels. If you add another, the last one
wins and the workflow removes the old one.

| Label | Means | Set by |
|---|---|---|
| `idea` | Not decided yet | The Feature request form, or you |
| `ready-for-spec` | Write the spec | **Only you** |
| `spec-being-written` | The Research Agent is working | Workflow |
| `spec-pr-raised` | The spec waits for your review | Workflow |
| `spec-approved` | Build it | **Only you**: merge the spec PR, or add this label |
| `being-built` | The Dev Agent is working | Workflow |
| `build-pr-raised` | The code waits for your review | Workflow |
| `live` | Merged. The issue is closed | Workflow |
| `on-hold` | Paused, or the Dev Agent stopped and its comment says why | You or the Dev Agent |
| `dropped` | Will not be done. The issue is closed | You |

"You" means a person with the right role: write access or more for
`ready-for-spec`, maintainer or admin for `spec-approved`. The workflow looks up
who added the label or merged the spec. A label added by anyone else, or by a
bot, starts nothing.

## Other labels

- **`waiting-for-you`**: a question needs your answer, and nothing starts for
  the item meanwhile. Remove the label when you have answered, or add
  `ready-for-spec` or `spec-approved` again to answer and restart in one step.
- **`needs-design`**: the spec waits until you have chosen a design. Merging the
  designer's PR as a maintainer or admin removes it; to go on without a design,
  remove it yourself. See [design/README.md](design/README.md). While it waits,
  the workflow writes on the issue how to ask the designer.
- **`for-a-person`**: "For a person. Agents: leave this alone." No agent starts for
  the item, whatever its status, and the workflow says so if someone adds
  `ready-for-spec` or `spec-approved`. Remove the label to hand it to the agents.
- **`needs-research`**, **`security-review`**: the spec starts with research and
  sources, or gets a security checklist. They change what the agents do, not when.
  The Feature request form adds these labels and `needs-design` from its answers:
  [LABELS.md](LABELS.md#1b-labels-from-the-feature-request-form).
- **`priority: high`**, **`priority: normal`**, **`priority: low`**: without one,
  an item counts as normal.
- **`stream: …`**: one label per stream of work, such as `stream: app`. Items
  without one form a stream of their own. To create them, set a variable and
  run **Setup labels**:

  ```bash
  gh variable set ROADMAP_STREAMS --body "app, website"
  ```

  ```bash
  gh workflow run setup-labels.yml
  ```

## Lines in the issue text

The Feature request form adds these. All are optional.

| Line | Example | Effect |
|---|---|---|
| `**Needs first:**` | `#12, #14` | The build waits until those issues are live. Use issue numbers only; other text is asked about |
| `**Order:**` | `3` | Lower goes first among items of the same priority |
| `**Question for you:**` | | The workflow writes its question here and also comments, so you get a notification. If you write your own text here, it is never changed |

## Approving a spec

You approve once, in one of two ways:

1. **Merge the spec PR.** The build starts by itself.
2. **Add `spec-approved` to the issue** while the PR is still open. The Dev
   Agent takes the spec from that PR and includes it in its own, so you can
   close the spec PR once the build is merged.

If the feature has a UI (`ux-required`), the build also waits for the UX
Agent's design PR. The UX Agent works from a merged spec, so use option 1.

**Approval starts an agent that spends credits**, with no further question.
Merging the build PR is always a separate decision, and always yours.

## Split a big idea first

An idea that is too big for one spec becomes several issues in the right order: run
`/split-idea` with a description in a Claude Code session. It opens a pull request
with a plan. When you merge it, each item becomes an `idea` with its priority, `Order`
and `Needs first`. Nothing starts until you add `ready-for-spec`. Guide:
[plans/README.md](plans/README.md).

## Bugs take a short path

An issue with the label `bug` gets one page instead of a full spec. Open it with the
**Bug** form, which adds the label.

1. Add `ready-for-spec`. The Research Agent writes one `spec.md`: what happens, what
   should happen, how to reproduce it, where that was agreed, the likely cause, and
   the test that will prove the fix. If something is unclear, it asks.
2. Approve it as above. The Dev Agent writes the failing test first, then the fix.
3. The check `bug-proof` runs the new test on the old code. It fails if the test
   passes there: [TESTING.md](TESTING.md#bug-fixes).

**New behaviour is not a bug.** The agent then writes nothing and asks you to remove
the label `bug`, for a full spec. Issues that a failed workflow filed also have `bug`:
they start nothing, and take the short path if you add `ready-for-spec`.

## Errors of the live app

If you [set it up](SETUP.md#errors-of-the-live-app-sentry-optional), each new error of
the live app is an `idea` with `bug` and `production-error`. Add `ready-for-spec` for the
short path above, or `dropped` if you don't mind the error: it then stays closed. If an
error comes back more than an hour after its issue was closed as `live`, the issue opens
again as an `idea`.

## What starts, and when

The workflow runs when you change a label, close an issue, or open or merge a
PR, when an agent finishes, and once a day (01:13 UTC). Every run looks at all
items, corrects them, then starts what is ready:

- **Specs:** one at a time in each stream. A spec that waits for your answer does
  not hold up the others.
- **Builds:** one at a time in each stream, and none while a build PR of that
  stream waits for you. Everything in **Needs first** must be live.
- **Which goes first:** highest priority, then lowest Order, then oldest issue.

To run it now: `gh workflow run roadmap.yml`.

While the agents are in preview mode (`staged: true`), they open no PRs, so
an item stays at `spec-being-written` and asks you about it after 12 hours.

## A board to look at (GitHub Projects)

Optional. **Each card on the board is one of this repo's issues**, not a copy.
Create an issue and it shows up on the board; its label tells the agents what to
do. The agents read the issue, not the board: a workflow's own token can't read
a personal board, and Claude's cloud sessions can't either. So to start a spec,
add `ready-for-spec` to the issue (you can do that from its card). Moving a card
to another column changes nothing.

1. Your profile → **Projects → New project → Table**.
2. Project **⋯ → Workflows → Auto-add to project**: choose this repo, enter the
   filter below, and turn it on. Auto-add only covers new and changed issues.

   ```text
   is:issue label:idea,ready-for-spec,spec-being-written,spec-pr-raised,spec-approved,being-built,build-pr-raised,on-hold
   ```

3. Add the issues that already exist: **+ → Add item from repository**.
4. Show the **Labels** column. Save one view for each thing you look at often:

   | View | Filter |
   |---|---|
   | Waiting for me | `is:open label:waiting-for-you,spec-pr-raised,build-pr-raised` |
   | In progress | `is:open label:spec-being-written,being-built` |
   | Next | `is:open label:ready-for-spec,spec-approved` |
   | Ideas | `is:open label:idea` |

The same filters work without a board, on the repo's **Issues** page.

## Moving an existing roadmap here

1. Check who can read this repo's issues. If it is public, decide what may be
   copied first.
2. Run **Setup labels**. On a repo made from an older version of this template
   it also renames the old labels: `needs-spec` → `ready-for-spec`,
   `needs-clarification` → `waiting-for-you`, `spec-in-review` →
   `spec-pr-raised`, `in-review` → `build-pr-raised`, `blocked` → `on-hold`.
3. **Turn the workflow off while you copy**, or it starts agents for items that
   arrive as `ready-for-spec` or `spec-approved`:
   `gh workflow disable roadmap.yml`, and later `gh workflow enable roadmap.yml`.
4. Give each item one issue: reuse the issue it already has, with its status,
   stream and priority as labels.
5. Compare the two lists, then turn the workflow on and stop whatever worked
   through the old roadmap. Two robots on one roadmap pick the same items.

## When something looks wrong

| You see | Reason |
|---|---|
| `spec-approved` stays, with a question | There is no spec PR for the item. Add `ready-for-spec` to have the spec written |
| `ready-for-spec` stays, with `needs-design` | The spec waits for a design. Merge the designer's PR, or remove `needs-design` |
| `ready-for-spec` or `spec-approved` stays | Another item of the stream is in progress, **Needs first** is not live, a design is not merged, or `waiting-for-you` is on. The run's log lists what it started |
| "was not added by someone who may do that" | The person's role is too low, or a bot added the label. A maintainer removes it and adds it again |
| "no PR yet" after 12 hours | Preview mode, an approval that is waiting, or a failed run. See the Actions tab |
| A Dependabot PR says "Fixes #5" and item #5 does not change | Right: that text is another project's release notes, so those PRs are ignored |
| An issue labeled `roadmap` and `bug` | The workflow failed. Nothing starts until a run succeeds; the issue links to the log |
