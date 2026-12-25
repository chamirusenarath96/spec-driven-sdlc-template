# .specify/

Files of [Spec Kit](https://github.com/github/spec-kit) v1.5.1. How they are used
and upgraded: [docs/SETUP.md](../docs/SETUP.md#4-review-the-project-rules-spec-kit).

- `memory/constitution.md`: **the project rules.** Yours to change, through a
  pull request.
- `templates/`: Spec Kit's templates for specs, plans and tasks. Don't edit them,
  an upgrade overwrites them. Put your own version in `templates/overrides/`.
  `data-model-template.md` and `research-template.md` are this repo's own.
- `scripts/`, `workflows/`, `integrations/`: used by Spec Kit itself.

The commands are in `.claude/skills/speckit-*/SKILL.md`.
