# Design skills: what the agents use and how

The designer and the UX, Dev, Review, Fix and UI agents read four third-party skills. They are **not committed**: `.claude/skills.lock.json` pins each one to a repository, a commit and a content hash, and every agent run installs them with `python3 scripts/skills.py install` before the agent starts. Run the same command on your machine to use them in Claude Code.

| Skill | Source | What it is for |
|---|---|---|
| `impeccable` | [pbakaus/impeccable](https://github.com/pbakaus/impeccable) | Design commands: shape a new screen, audit and critique an existing one, then targeted fixes (polish, layout, typeset, colorize, clarify, adapt, harden, distill, quieter, bolder, animate, onboard). Also writes `PRODUCT.md` and `DESIGN.md`. |
| `shadcn` | [shadcn-ui/ui](https://github.com/shadcn-ui/ui) `skills/shadcn` | The component rules: which shadcn/ui component to use, how to compose it, semantic tokens, forms, icons. |
| `web-design-guidelines` | [vercel-labs/agent-skills](https://github.com/vercel-labs/agent-skills) | The review checklist (`references/command.md`): accessibility, focus, forms, motion, typography, performance. |
| `frontend-design` | [anthropics/skills](https://github.com/anthropics/skills) | Visual direction for genuinely new surfaces, so they don't look templated. |

The agents also read skills that are not about design: `test-driven-development`,
`verification-before-completion`, `systematic-debugging` and `receiving-code-review`
(Dev, Fix), `react-best-practices` (Dev, Review), and `differential-review`
(Security). They are pinned, vetted and updated the same way. The Writer's skills
(`voice`, `story`, `factcheck`, `anti-ai`) are this repository's own, committed in
`.claude/skills/`. Which agent reads which: [docs/AGENTS.md](../../docs/AGENTS.md#skills-and-standards-by-agent).

## Rules every agent follows

1. **Components are shadcn/ui.** Every UI the agents build or refine uses shadcn/ui components (added with `npx shadcn@latest add`, never hand-copied from GitHub), composed the way `shadcn/SKILL.md` and `shadcn/rules/*.md` say: semantic tokens (`bg-primary`, `text-muted-foreground`), built-in variants before custom classes, `gap-*` not `space-*`, `FieldGroup` + `Field` for forms, `Empty`, `Alert`, `Skeleton`, `Badge`, `Separator` instead of custom markup. Don't add a second component library. If the project is not set up for shadcn yet (no `components.json`), the plan must include setting it up; say so rather than hand-rolling components.
2. **`DESIGN.md` is the design guideline.** It sits at the repo root, in the format impeccable's `reference/document.md` describes (tokens in YAML frontmatter, then Overview, Colors, Typography, Layout, Elevation & Depth, Shapes, Components, Do's and Don'ts). Tokens map onto shadcn's CSS variables in the global stylesheet. `PRODUCT.md` (users, purpose, constraints) sits next to it. If `DESIGN.md` is missing, the UX Agent asks for it instead of inventing one (see "Setting the design guideline").
3. **Nobody is there to answer questions in a routine.** impeccable and frontend-design often say "ask the user and wait". In a routine, decide from the spec, `PRODUCT.md` and `DESIGN.md`, write each decision and why into `ux.md` (or the PR comment), and let the human review be the approval. Ask on the issue only for things you cannot reasonably choose (brand colours, legal copy, priority between flows).
4. **No launcher, no browser.** impeccable's `scripts/` folder is not installed: its launcher downloads and runs a native binary. The skill's own "launcher unavailable" path applies: read `PRODUCT.md` and `DESIGN.md` directly and continue. Commands that need the launcher or a live browser (`live`, `generate`, `new-work`'s decision page, `detect`, `motion-capture`) are not available; use `shape`, and for critique use its read-only/delegated mode. List anything that needs a real browser or assistive-technology test as a hand-off for a person.

## Which impeccable command, when

| Situation | Agent | Commands (files under `.claude/skills/impeccable/reference/`) |
|---|---|---|
| Set up the design guideline | UX Agent, on a `design-system` issue | `init.md` (PRODUCT.md), `document.md` seed mode (DESIGN.md), mapped to shadcn with `shadcn/customization.md` |
| Choose a design before the spec | Designer, in a Claude Code session | `craft-floor.md` as the minimum bar, with `frontend-design` for the directions and the shadcn rules for the parts |
| A spec needs new screens | UX Agent | `shape.md` for the brief, `craft-floor.md` as the minimum bar, `operate.md` for app screens, `frontend-design` for the visual direction. Check against `web-design-guidelines`. |
| A spec changes existing screens | UX Agent | First `audit.md` and `critique.md` (+ `critique-rubric.md`) on the current screens; record the findings in `ux.md`. Then the commands that fix them: `polish`, `layout`, `typeset`, `colorize`, `clarify`, `adapt`, `harden`, `distill`, `quieter`, `bolder`, `animate`, `onboard`. |
| Building the UI | Dev Agent | Build from `ux.md` and `DESIGN.md` with shadcn components. `polish.md` as the last pass. |
| Reviewing UI in a PR | Review Agent | `web-design-guidelines/references/command.md`, the shadcn rules, and `DESIGN.md`. Comments only. |
| Refining UI in an open PR | UI Agent (`/ui <command>` on the PR) | The named command, scoped to the UI files the PR changes. `audit` and `critique` reply with findings; the others push a commit. |
| A review comment about UI | Fix Agent (`/fix`) | The shadcn rules and the matching impeccable command for the comment. |

## When they disagree

Use the first one in this list that covers the question:

1. The spec, the merged `ux.md` and `DESIGN.md`.
2. Accessibility: WCAG 2.2 AA.
3. The shadcn rules (which component, how it is composed, tokens).
4. `web-design-guidelines`.
5. impeccable.
6. `frontend-design`.

Settled conflicts:

- **Fonts and palettes.** frontend-design and impeccable push away from generic defaults; shadcn's presets are deliberately neutral. `DESIGN.md` decides. Express any custom colour or font as a shadcn CSS variable, never as raw Tailwind colours in components.
- **Letter case.** web-design-guidelines asks for Title Case on headings and buttons; frontend-design asks for sentence case. Follow `DESIGN.md`; if it says nothing, use sentence case and record that.
- **Touch targets.** 44×44 CSS px is the design target; 24×24 (WCAG 2.5.8) is the floor review checks.
- **Mockups.** The UX Agent's mockups are static HTML, so they can't import shadcn. They use shadcn's CSS variables and mark every element with the component it stands for (`data-component="Button variant=outline"`), so the Dev Agent knows exactly what to build.

## Setting the design guideline

Open a "Choose a design guideline" issue (**New issue → Design guideline**) if there is no `DESIGN.md`. Its form asks which guideline to follow (a shadcn preset, an existing brand, a public design system, or "let the UX Agent propose"), the kind of product, light/dark, accessibility target and references. Put it on the board in `Designing`, and the UX routine writes `PRODUCT.md` and `DESIGN.md` from the answers and opens a `ux:` PR. Or ask the designer in a Claude Code session for a new project's look. Merge it before the first UI spec. You can also write `DESIGN.md` by hand.

## Changing, adding or updating a skill

Skills are dependencies, so they're changed like dependencies:

- **Customize:** fork the skill's repository, change what you need, and point the entry's `repo` and `ref` at your fork (add the fork to `allowed_sources`). Then run `python3 scripts/skills.py pin` to refresh `sha256`.
- **Add:** add an entry with `repo`, `path`, a full 40-character `ref`, an `include` list of the files to install, and run `pin`. Read every included file before you open the PR.
- **Updates:** run `python3 scripts/skills.py check-updates` now and then, or ask for it in a Claude Code session. It moves each pin to upstream's latest commit; open a PR with the diff and read it. Nothing changes until someone merges it.

Every install vets the skills (`skills.py install`, run at the start of every routine, and by the Review routine when the lock file changes): the source must be allowlisted, the content must match its hash, and the files are scanned for hidden Unicode, instructions hidden in HTML comments, prompt injection, concealment ("don't tell the user"), reads of secrets or the environment, exfiltration, pipe-to-shell, encoded payloads, bundled scripts or binaries, and frontmatter `allowed-tools` that grant shell or write access. A blocking finding stops the install and the routine stops with it. A reviewed exception goes in the entry's `vet_allow` with a reason (the shadcn entry has two). The gate helps the person reviewing the PR; it can't prove a skill is safe, so still read the diff.

## Licences

impeccable and frontend-design are Apache-2.0 (their licence file is installed with them), shadcn is MIT (installed as `LICENSE.md`), and web-design-guidelines is MIT as stated in the vercel-labs/agent-skills README (that repository has no LICENSE file).
