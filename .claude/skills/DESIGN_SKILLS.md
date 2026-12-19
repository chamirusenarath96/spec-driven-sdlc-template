# Design and accessibility skills

Four third-party skill sets, vendored here so the UX, Dev, Review and Fix agents can read them on the runner without network access. Each was read in full before it was added. The files are byte-for-byte the upstream files at the pinned commit; nothing was edited. Update them only by repeating that: pin a new commit, read every changed line, then copy.

## Which agent reads what

| Skill | Files | UX | Dev | Review | Fix |
|---|---|---|---|---|---|
| frontend-design | `frontend-design/SKILL.md` | yes | yes | | |
| bencium-controlled-ux-designer | `bencium-controlled-ux-designer/SKILL.md` plus its four reference files | yes | | | |
| web-design-guidelines | `web-design-guidelines/references/command.md` (the rules) | yes | yes | yes | |
| AccessLint | `shared/methodology.md`, `accessibility-inspect/references/checkpoints.md`, `accessibility-fix/SKILL.md` | yes | | yes | yes |

- **UX Agent:** `frontend-design` for the visual direction (palette, type, layout). `bencium-controlled-ux-designer` for the design system, motion, responsive and accessibility detail in `ux.md`. Check the mockups against `web-design-guidelines` and the AccessLint checkpoints before opening the PR.
- **Dev Agent:** build exactly what `ux.md` says. Use `frontend-design` only where `ux.md` leaves something open. Check your UI code against `web-design-guidelines` before you push.
- **Review Agent:** review UI files against `web-design-guidelines`, and grade accessibility findings with the AccessLint severity and evidence scale (● verified, ◐ needs a person, ○ needs assistive-technology testing).
- **Fix Agent:** for accessibility comments, follow `accessibility-fix`: apply mechanical fixes as given, and leave a `TODO` with the rule for anything that needs judgment (alt text, labels, copy). Don't invent content.

## When they disagree

Use the first one in this list that covers the question:

1. The spec and the merged `ux.md`.
2. Accessibility: WCAG 2.2 AA and the AccessLint methodology.
3. `web-design-guidelines`.
4. `frontend-design`.
5. `bencium-controlled-ux-designer`.

Known conflicts, settled:

- **"Always ask before design decisions" (Bencium) and "confirm with the client" (frontend-design).** In the workflows nobody is there to answer. Make the decision, record it and why in `ux.md`, and let the human review of the `ux:` PR be the approval. Ask on the issue only when the spec leaves out something you can't reasonably choose, such as brand colours that must match an existing product.
- **Stack.** Bencium assumes shadcn/ui, Tailwind, Phosphor icons, sonner and framer-motion. Use the project's own stack and don't add those libraries unless the spec or plan says so.
- **Focus styles.** Never remove the outline without a visible `:focus-visible` replacement. The `focus:outline-none` examples in Bencium only meet that because they add a ring.
- **Tab order.** Don't use positive `tabindex` values (Bencium's form example). Keep DOM order equal to visual order.
- **Touch targets.** Use 44×44 CSS px (Bencium) as the design target; 24×24 (WCAG 2.5.8) is the floor that review checks.
- **Palette.** frontend-design lists warm cream with terracotta, and near-black with one acid accent, as generated-looking defaults. Bencium suggests "terracotta + charcoal". Don't use those unless the spec asks for them.
- **Letter case.** web-design-guidelines asks for Title Case on headings and buttons. frontend-design asks for sentence case. Follow the project's existing copy; if there is none, use sentence case and record the choice in `ux.md`.

## AccessLint on the runner

`accessibility-scan` and `accessibility-diff` run `npx -y @accesslint/chrome@latest` and `npx -y @accesslint/cli@latest`. `accessibility-fix`, `accessibility-audit` and `accessibility-inspect` expect the AccessLint MCP server or a browser MCP. None of those are available to the agents: their shell allowlists don't include `npx`, and the network is locked to the defaults. So on CI the agents use the methodology, the checkpoints and the fix rules for static checks of the code and mockups, and report anything that needs a live browser or assistive technology as a ○ hand-off for a person.

On your own machine, Claude Code asks before it runs those `npx` commands. They install the latest published version each time. If you want to use them, pin a version you have checked (for example `@accesslint/cli@<version>`) instead of `@latest`.

## Provenance

| Skill | Source | Pinned commit | Licence |
|---|---|---|---|
| frontend-design | [anthropics/skills](https://github.com/anthropics/skills/tree/c82f95bc9d46711013adb11f692bcd915f559ce0/skills/frontend-design) `skills/frontend-design` | `c82f95bc9d46711013adb11f692bcd915f559ce0` | Apache-2.0, see `frontend-design/LICENSE.txt` |
| web-design-guidelines | [vercel-labs/agent-skills](https://github.com/vercel-labs/agent-skills/tree/18e8440f8e9eebe072fe1617bf19af957e942a97/skills/web-design-guidelines) `skills/web-design-guidelines` | `18e8440f8e9eebe072fe1617bf19af957e942a97` | MIT, stated in the repository README (the repository has no LICENSE file). The rules file is itself pinned to `vercel-labs/web-interface-guidelines@434b7f9`, SHA-256 `d246b026f4f29b5823a9cc857f9edf3d2507002e055e32040cadeaf3b38e0234` |
| AccessLint (`accessibility-*`, `shared/`) | [AccessLint/skills](https://github.com/AccessLint/skills/tree/10157b05bf7edac11796094c2dd9779a76c8264c) `skills/` | `10157b05bf7edac11796094c2dd9779a76c8264c` | MIT, stated in the repository README (the repository has no LICENSE file) |
| bencium-controlled-ux-designer | [bencium/bencium-marketplace](https://github.com/bencium/bencium-marketplace/tree/00261c116a1daa02c7ade19d9ad2a6820a75913a) | `00261c116a1daa02c7ade19d9ad2a6820a75913a` | MIT, see `bencium-controlled-ux-designer/LICENSE` (copied from the repository root) |

`shared/` is not a skill. It holds the methodology the AccessLint skills link to as `../shared/methodology.md`, so it has to sit next to them.
