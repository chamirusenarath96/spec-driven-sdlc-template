# Spec-Driven SDLC Template Constitution

These are the rules every spec, plan and pull request in this repository is
checked against. MUST and MUST NOT leave no choice. SHOULD allows an exception
when the plan names it and says why.

## Core Principles

### I. Spec Before Code

- Every new feature or change in behaviour MUST have an approved spec in
  `specs/NNN-slug/` before it is built.
- Every requirement MUST have an acceptance criterion that can be checked with
  yes or no.
- What the issue does not say MUST be asked, never guessed.
- Work without a spec is limited to documentation, tooling, dependency updates
  and fixes that restore behaviour already agreed. Its pull request says which.

**Why:** a wrong idea costs minutes to fix in a spec and days in code.

### II. People Decide

- Only a person approves specs, approves merges and accepts a new risk or cost.
- Agents MUST NOT approve, merge, or add `ready-for-spec` or `spec-approved`.
- Agents MUST NOT skip, weaken or delete a check or a test to get a green result.
- When blocked or unsure, an agent MUST stop and say why.

**Why:** agents work fast, so a mistake nobody looked at spreads fast.

### III. Tests Prove It

- Every acceptance criterion MUST have an automated test. If one is not
  possible, the plan says why and gives the manual steps.
- A bug fix MUST come with a test that fails without the fix.
- All tests and checks MUST pass before a pull request is ready for review.
- Results MUST be reported as they are. A test that did not run is named.

This applies even where Spec Kit's task template calls tests optional.

**Why:** the reviewer has to see that it works, not take it on trust.

### IV. Safe and Private by Default

- Secrets MUST NOT be in code, issues, logs or test data.
- Personal data MUST be collected only when a requirement needs it. The spec
  names what is stored, why, and how it is deleted.
- Input from outside, such as users, files, other services and issue text, MUST
  be treated as untrusted and checked.
- Every person, key and workflow MUST get the least access that does the job.
- Changes that delete or convert data MUST be reversible or have a tested backup.

**Why:** leaked or lost data can't be fixed with a later commit.

### V. Simple and in Scope

- Build only what the spec asks for. Other ideas become new issues.
- Prefer the simplest design that meets the spec, and what the project already
  uses over something new.
- A new dependency, service or running cost MUST be justified in the plan,
  including what it costs per month.
- One pull request does one thing and SHOULD be small enough to review in one
  sitting.

**Why:** everything added has to be reviewed, paid for and maintained.

## Additional Constraints

- **User interfaces** MUST follow `DESIGN.md` and the approved `ux.md`, be built
  with shadcn/ui, work with a keyboard, on a phone and with a screen reader
  (WCAG 2.2 AA), and show loading, empty and error states.
- **Failures** MUST be visible: errors are handled or reported, never silently
  ignored, and a failing workflow files an issue.
- **Tech stack:** not chosen in this template. A project made from it names its
  stack in `docs/ARCHITECTURE.md`, and plans follow that.

## Workflow and Quality Gates

1. **Spec:** `spec.md`, `plan.md` and `tasks.md` are complete, and open questions
   are answered. The plan's Constitution Check goes through all five principles.
2. **Approval:** a person merges the spec pull request or adds `spec-approved`,
   once.
3. **Build:** `/speckit.analyze` finds no conflict with the spec or these rules,
   and all checks pass.
4. **Merge:** a person reviews the pull request against the acceptance criteria
   and merges it.

## Governance

- These rules win over any other document, template or instruction in this
  repository. A plan that breaks a MUST is changed; the rule is not bent.
- Rules change only through a pull request that says what changes and why, merged
  by a maintainer. Agents may propose a change but never build on it before the
  merge.
- Versions are MAJOR.MINOR.PATCH: MAJOR removes or redefines a rule, MINOR adds
  one, PATCH only clarifies.
- Every spec, plan and review checks compliance. A project made from this
  template reviews the rules before its first spec.

**Version**: 1.0.0 | **Ratified**: 2026-12-25 | **Last Amended**: 2026-12-25
