# GitHub Project setup

This pipeline assumes a GitHub Project (v2) with a custom **Status** single-select
field driving the state machine in [AGENTS.md](AGENTS.md).

## One-time setup for a new project generated from this template

1. Create a Project: repo → **Projects** tab → **New project** → Board.
2. Add a single-select field named `Status` with these options, in order:
   - `Backlog`
   - `Spec In Progress`
   - `Spec Ready for Review`
   - `Approved for Dev`
   - `In Development`
   - `In Review`
   - `Changes Requested`
   - `Done`
3. Add a workflow (Project → **⋯** → **Workflows**) to auto-add issues to
   `Backlog` when opened, and PRs to `In Review` when opened, so nothing
   silently misses the board.
4. Note the Project's node ID and each Status option's ID — the agents move
   items via the GraphQL API (`updateProjectV2ItemFieldValue`), which needs
   these IDs:

   ```bash
   gh api graphql -f query='
     query($org: String!, $number: Int!) {
       organization(login: $org) {
         projectV2(number: $number) {
           id
           fields(first: 20) {
             nodes {
               ... on ProjectV2SingleSelectField {
                 id
                 name
                 options { id name }
               }
             }
           }
         }
       }
     }' -f org=<your-org-or-user> -F number=<project-number>
   ```

   (Use `user(login: ...)` instead of `organization` if this is a personal
   project.) Store the resulting Project ID, Status field ID, and each
   option's ID as repo variables or reference them in your own
   automation — this template doesn't hardcode them
   since they're generated per-project.

5. Link the Project to the repo if it isn't already (Project → **Settings**
   → **Manage access**, or `gh project link`).

## Automating status transitions

The agents have no Project access. Use the Project's built-in workflows from
step 3 (auto-add, status on merge or close) or move items by hand.
