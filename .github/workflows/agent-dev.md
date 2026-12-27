---
# Dev Agent. After editing: `gh aw compile`, commit this file AND
# agent-dev.lock.yml. Never edit the lock file by hand.
on:
  # Started by roadmap.yml for an issue labeled spec-approved, on behalf of the
  # person who approved the spec; `roles` is checked against that person.
  workflow_dispatch:
    inputs:
      item_number:
        description: Issue number to build
        required: true
        type: string
  # Only admins and maintainers can start it. Merging the PR it opens stays
  # manual (protect main, docs/SETUP.md). To require approval before every
  # run as well, add `manual-approval: agent-approval` (an environment with
  # required reviewers) and recompile.
  roles: [admin, maintainer]

permissions:
  contents: read
  issues: read
  pull-requests: read

# Copilot engine, same token and billing as agent-research.md.
engine:
  id: copilot
  model: sonnet

tools:
  # Only the issue tools: every tool's description is sent, and paid for, with
  # the agent's first request.
  github:
    toolsets: [issues]
  edit:
  # mkdir: the edit tool cannot create parent directories, so without it the
  # agent cannot add files under a folder that does not exist yet.
  # Copilot CLI matches entries by command name ("mkdir:*", "npm test:*"),
  # so an entry with flags such as "mkdir -p:*" never matches.
  # "npx shadcn@latest" lets it add shadcn/ui components; nothing else via npx.
  # "npm install" and "npm create" let it scaffold a new app and add the
  # packages the plan names (the prompt limits it to those). "node:*" adds
  # nothing "npm run" can't already do, and lets it check versions.
  bash: ["git status", "git diff:*", "git log:*", "ls:*", "cat:*", "grep:*", "mkdir:*", "node:*", "which:*", "npm --version", "npm ci", "npm install:*", "npm create:*", "npm test:*", "npm run:*", "npx shadcn@latest:*"]

network:
  # ui.shadcn.com: the shadcn CLI downloads components from its registry.
  allowed: [defaults, node, ui.shadcn.com]   # swap `node` for your stack's ecosystem

# AI credits (1 credit = $0.01). Copilot Pro includes 1,500 a month, so these
# caps are sized to fit it. Raise them after checking real usage (gh aw logs).
max-ai-credits: 500
max-daily-ai-credits: 800
timeout-minutes: 45

# Installs the design skills pinned in .claude/skills.lock.json before the
# agent starts (outside the agent's firewall). Fails the run if a skill's
# source, content hash or vetting check does not pass, so the agent never
# reads an unvetted skill.
steps:
  - name: Install vetted agent skills
    run: python3 .github/scripts/skills.py install
  # The label spec-approved also approves a spec whose PR is still open.
  - name: Add the approved spec if its PR is still open
    env:
      GH_TOKEN: ${{ github.token }}
      DEFAULT_BRANCH: ${{ github.event.repository.default_branch }}
      ITEM: ${{ github.event.inputs.item_number }}
    run: bash .github/scripts/roadmap.sh spec-files "$ITEM"

safe-outputs:
  staged: true            # preview only. Remove once the previews look right.
  threat-detection: true
  # github-app:
  #   client-id: ${{ vars.AGENT_APP_CLIENT_ID }}
  #   private-key: ${{ secrets.AGENT_APP_PRIVATE_KEY }}
  create-pull-request:
    draft: true
    title-prefix: "feat: "
    labels: [agent-generated]
    # Exclusive allowlist: adjust to your project layout.
    # components.json and package*.json change when shadcn components are added.
    # docs/ARCHITECTURE.md: the first build names the tech stack there. One file
    # outside this list blocks the whole PR.
    allowed-files: ["src/**", "tests/**", "specs/**", "docs/ARCHITECTURE.md", "**/components.json", "**/package.json", "**/package-lock.json"]
  # target: a dispatched run has no triggering issue, so name the item here.
  add-comment:
    target: ${{ github.event.inputs.item_number }}
    max: 1
  add-labels:
    target: ${{ github.event.inputs.item_number }}
    allowed: [build-pr-raised, on-hold]
    max: 1
---

# Dev Agent

Follow the persona in `.claude/agents/dev-agent.md`.
Then read `docs/LESSONS.md`: corrections that people made before, so don't repeat those
mistakes. `.specify/memory/constitution.md` wins over it. Never change that list.

Spec Kit steps such as `/speckit.implement` are prompt files, not shell
commands. For each one, open `.claude/skills/speckit-<name>/SKILL.md` (Spec Kit 1.x) or
`.claude/commands/speckit.<name>.md` (older Spec Kit), whichever exists, and follow its instructions, using the
text after the command name as its argument.

Your shell can't run Spec Kit's scripts (`.specify/scripts/`), and doesn't need
to: they only report paths and templates. Where a command says to run one, use
these instead and continue:

- Feature directory: the `specs/NNN-slug/` of this issue (step 2). Its files are the
  available documents; ignore the missing `.specify/feature.json`
- Templates: `.specify/templates/<name>.md` (read `overrides/<name>.md` in that
  folder instead if it exists)
- Project rules: `.specify/memory/constitution.md`. They win over the templates.

**Save credits:** create every folder you need in one step and wait for it to
finish before you write files. A file written in the same step as its folder
fails, and writing it again costs as much as the first time.

Target issue: #${{ github.event.inputs.item_number }}.

Whenever a step below says to stop, comment why and add the label `on-hold`.

1. **Blockers first.** If the issue depends on another issue that is still
   open, say which one and stop.
2. Find the `specs/NNN-slug/` directory for this issue. It is approved. If its
   PR is still open, the files are already in your checkout but not on the
   default branch: include them unchanged in your pull request, and say in its
   description that it contains that spec, so the spec PR can be closed. If
   there is no such directory, stop.
3. **Front end.** If `spec.md` says "UI/UX design: done", the design is the
   `ux.md` next to it and the page it links to in `docs/design/`; if `ux.md` is
   missing, stop. If `spec.md` says "UI/UX design: required" (or the issue
   has the label `ux-required`), `specs/NNN-slug/ux.md` must also be on the
   default branch. If it is not, say that the UX design must be merged first
   (add `needs-ux` to start the UX Agent) and stop. With the design in place, build every UI change exactly as `ux.md` and its mockups
   show: layout, states, copy, accessibility. Do not invent design. For any UI
   work, follow `.claude/skills/DESIGN_SKILLS.md`: build with **shadcn/ui**
   components (each mockup element's `data-component` names it; add missing
   ones with `npx shadcn@latest add <name>`, never by copying files from
   GitHub), compose them as `shadcn/SKILL.md` and `shadcn/rules/*.md` say, and
   use the tokens in `DESIGN.md` as shadcn CSS variables, never raw colours.
   Your shell runs only the commands listed in this workflow's `bash:`
   setting (git, ls, cat, grep, mkdir, node, npm ci/install/create/test/run,
   `npx shadcn@latest`). Run them directly; a refusal of some other command
   does not mean npm is blocked.
   If the plan calls for a new app (for example Vite + React + TypeScript),
   scaffold it with `npm create vite@latest <dir> -- --template react-ts`
   (or write the files yourself), then `npm install` only the packages
   `plan.md` names, and set up shadcn with `npx shadcn@latest init`.
   Commit the lockfile; never commit `node_modules/` or build output.
   Use `frontend-design` only where `ux.md` leaves something open. Before
   opening the PR, do a final pass with `impeccable/reference/polish.md` and
   check your UI code against `web-design-guidelines/references/command.md`.
   **A bug** (`spec.md` has the line `**Type**: Bug`) has no plan, tasks or
   `ux.md`. Instead of steps 3 to 5: write the test the part "Proof" describes, run
   it and see it fail for the reason the page gives, then make the smallest fix, and
   run all tests and the linter. A browser test can't run here: say so. If the
   test passes before the fix, or the cause is another one, stop. Other
   problems you find are not part of this: list them in the pull request.
4. Run `/speckit.analyze`. Stop if it finds a real gap.
5. Run `/speckit.implement`, then the tests and linter (not `test:browser`: write
   those tests as the persona says, and the check `browser` runs them on your PR). Create any missing
   directory with `mkdir -p <dir>` before writing files into it.
6. Open one pull request with `Closes #<issue>` and a link to the spec, and add
   the label `build-pr-raised`. For a bug, name the test and quote how it failed
   before the fix; the check `bug-proof` runs it on the old code again. If tests could not run, say so in the description.

You cannot write to GitHub directly; use safe outputs.
