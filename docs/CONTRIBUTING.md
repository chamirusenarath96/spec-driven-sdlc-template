# Contributing

This repo's default workflow is agent-run (see [AGENTS.md](AGENTS.md)), but
everything the agents do is also open to humans — you can draft a spec, open
an implementation PR, or leave a review yourself at any point in the
pipeline.

## For humans

1. Add an idea to the project board, or take an item and write `specs/NNN-slug/`
   yourself using the templates in `.specify/templates/`. Set **Who: A person** on it
   so no agent starts.
2. Merging a spec PR approves it, and the Dev Agent starts unless the item says
   **Who: A person**. Either is fine: the acceptance criteria in `spec.md` are the
   contract either way.
3. PRs are reviewed the same way whether opened by a human or the Dev Agent:
   against the linked spec's acceptance criteria.

## Conventions

- One spec directory per feature, numbered sequentially — see
  [specs/README.md](../specs/README.md).
- PRs should link their spec and use the PR template.
- Don't hand-edit an approved spec without updating the linked issue — the
  Dev Agent (and any human picking up the same issue) treats `specs/` as the
  source of truth.

## Local setup

See [SETUP.md](SETUP.md) for one-time setup (the board, the routines). Once your stack is filled in, add local dev instructions
here (install, run, test commands) — kept separate from `TESTING.md`, which
is specifically about the test suite.
