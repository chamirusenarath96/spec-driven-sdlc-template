# Notion roadmap

The roadmap lives in Notion. You decide there what gets built; GitHub does the
work and writes back what happened. `notion-roadmap.yml` connects the two with
plain Actions: no agent, no AI credits. Until it is configured it does nothing,
and the pipeline runs from GitHub labels alone.

## Words

| Word | Meaning |
|---|---|
| **Project** | The whole app. It holds every roadmap item. |
| **Roadmap item** | One feature or fix, as one row with its own page. |
| **Stream** | A line of work. Streams can move at the same time, but each builds one item at a time. |
| **Spec** | The written plan for an item, made before any code. |
| **PR** | A proposed change on GitHub, waiting for review. |
| **Picked by / Picked at** | Which agent is working on the item, and since when. |
| **Needs first** | Another item that must be live before this one is built. |
| **Question for you** | A decision only you can make. |

The **spec writer** is the Research Agent and the **implementer** is the Dev
Agent (see [AGENTS.md](AGENTS.md)).

## How an item moves

| Status | What it means | Who sets it |
|---|---|---|
| Idea | Noted, nothing happens yet | You |
| **Ready for spec** | The spec writer may take it | **You** |
| Spec being written | Picked by the spec writer | Spec run |
| Spec PR raised | The plan is ready to read | GitHub sync |
| **Spec approved** | It may be built, once the spec PR is merged | **You** |
| Being built | Picked by the implementer | Build run |
| Build PR raised | The code is ready for review | GitHub sync |
| Live | The build PR is merged | GitHub sync |
| On hold | Something is missing | You |
| Dropped | It won't be built | You |

So for each item you: set **Ready for spec**, read and merge the spec PR, set
**Spec approved**, then review and merge the build PR.

**Features with a UI** also get a design from the UX Agent after the spec PR is
merged. Merge its `ux:` PR before you set Spec approved; otherwise the
implementer stops, and Question for you says it is blocked. Once the design is
merged, set Spec approved again. Notion has no separate status for this step.

## When it updates

| When | What happens |
|---|---|
| Daily, 6:43 am (UTC+5:30) | Catch up, then start the spec writer |
| Daily, 8:47 am (UTC+5:30) | Catch up, then start the implementer |
| A PR is opened, edited, closed or merged; the agent asks a question or is blocked | That one item is updated, usually within a minute |
| Actions → **Notion roadmap** → Run workflow | `check`, `catch-up`, `spec` or `build`, right now |

- **Catching up** compares every open item with GitHub and corrects old PR
  links and statuses. It covers events that were missed, such as PRs opened
  with the default `GITHUB_TOKEN`, which start no workflows.
- **GitHub's schedule is approximate.** Runs can start late. To change the
  times, edit the two `cron` lines (UTC) in
  [`notion-roadmap.yml`](../.github/workflows/notion-roadmap.yml), and the build
  time again in its "Decide what to do" step.

### The rules

- **Specs:** in each stream, the lowest **Order** that is Ready for spec. Specs
  can be written ahead while another item is being built.
- **Builds:** in each stream, the lowest **Order** that is Spec approved, with
  its spec PR merged and everything in **Needs first** Live. Nothing starts
  while the stream has an item Being built or Build PR raised.
- **Needs first** takes item numbers (`031`), ranges (`031 to 034`), lists
  (`12, 14`) or exact titles. Text that matches nothing blocks the build and is
  reported in Question for you.
- **Question for you:** text from the automation starts with `From GitHub:` and
  is cleared when it no longer applies. Anything you write there is never
  changed. Answer the agent's questions on the issue or in Slack, not in this
  field.
- **To get a new spec** for an item, close its old spec PR, then set Ready for
  spec.
- **Started from a label:** adding `needs-spec` or `spec-approved` on GitHub
  still works, and updates the row whose **GitHub issue** field links that
  issue. An issue without a row is not added to the roadmap.

PRs are matched by their description: `Spec for #N` for a spec, `Closes #N` for
a build. The agents write these; do the same in PRs you open by hand.

## Setup

### 1. The roadmap in Notion

Duplicate an existing roadmap, or make a database with these fields. Names must
match exactly.

| Field | Type |
|---|---|
| Item | Title |
| No, Order | Number |
| Status | **Status** (not Select), with the ten options above |
| Stream, Priority, Area | Select (Priority and Area are for you; not read) |
| What and why, Needs first, Question for you | Text |
| Picked by | Select: Spec writer, Implementer |
| Picked at, Live since | Date |
| GitHub issue, Spec PR, Build PR | URL |
| Spec PR state, Build PR state | Select: Open, Merged, Closed |
| Project | Relation (optional, for several apps in one roadmap) |
| Private | Checkbox (optional; ticked rows are never started, see below) |

### 2. Give GitHub access to it

GitHub gets in with the token of a Notion **internal integration**. It can only
see what you share with it.

1. Open [notion.so/profile/integrations](https://www.notion.so/profile/integrations)
   and create an internal integration, for example "GitHub roadmap", in the
   workspace that holds the roadmap.
2. Under capabilities, allow **Read content** and **Update content** only. It
   needs no insert, comment or user access.
3. Give it access to the roadmap page: open the page in Notion →
   **⋯ → Connections** → add the integration. Share only that page, not a
   whole teamspace.
4. Copy the integration's secret and save it as a repo secret:

   ```bash
   gh secret set NOTION_TOKEN
   ```

5. In the database's settings, open **Manage data sources**, copy the data
   source ID (it is not the ID in the page's URL), and save it:

   ```bash
   gh variable set NOTION_DATA_SOURCE_ID --body "00000000-0000-0000-0000-000000000000"
   ```

6. Only if they apply:

   | Variable | When | Value |
   |---|---|---|
   | `NOTION_ACTOR` | The repo belongs to an organization | GitHub login of an admin or maintainer. Agents are started on their behalf. Defaults to the repo owner |
   | `NOTION_PROJECT_ID` | Several apps share one roadmap | Page ID of this app's row in the Projects database, which must be shared with the integration too |

In the other direction nothing is needed: the workflow uses the built-in
`GITHUB_TOKEN` to read PRs, create issues and start the agents. For PRs opened
by the agents to update Notion right away, the GitHub App from
[SETUP.md](SETUP.md) step 6 must be set up; without it they appear at the next
daily run.

### 3. Check it

```bash
gh workflow run notion-roadmap.yml -f task=check
```

**Expect:** a green run that says the roadmap is readable and has every field.
A red run names each missing field or status. Then set one small item to Ready
for spec and run `task=spec`. **Expect:** a new issue linked from the row, and
a Research Agent run. While the agents are in preview mode (`staged: true`) no
PR follows, so the row stays at Spec being written.

## Good to know

- **Who can start agents:** anyone who can edit the roadmap in Notion can start
  a spec or, once its spec PR is merged, a build. Both cost AI credits, and
  neither asks again. Keep the page's edit access as tight as the repo's. To
  approve every build run on GitHub as well, see
  [AGENTS.md](AGENTS.md#human-checkpoints).
- **What becomes public:** starting an item copies its title, What and why and
  page text to a GitHub issue. On a public repo everyone can read that. Tick
  **Private** to keep an item off GitHub. Images and tables are not copied; the
  issue links to the Notion page.
- **One robot per roadmap:** do not point this at a roadmap that another
  scheduled task already works through, or both will pick the same items.
- **If it fails:** a run that cannot read or update Notion files one issue
  labeled `notion`. If an agent cannot be started, its row goes back to its
  previous status.

| Symptom | Likely cause |
|---|---|
| Notion error 404 | The page is not shared with the integration, or the ID is the database's instead of the data source's |
| Notion error 401 | `NOTION_TOKEN` is wrong or was replaced |
| The agent run stops right after starting | `NOTION_ACTOR` lacks the needed role: write for specs, maintainer or admin for builds |
| A row stays at Spec approved | The stream is busy, Needs first is not Live, or the spec PR is not merged |
| A new item is missing for this app | **Project** is empty or points to another app (only with `NOTION_PROJECT_ID`) |
