# Spec: <feature name>

- **Issue:** #<issue-number>
- **Status:** Draft | Ready for Review | Approved | Implemented
- **Author:** research-agent (or human)

## Business requirement

<What problem does this solve, for whom, and why now. 2-4 sentences.>

## User needs

<Who is affected and what they need to be able to do.>

## In scope

- <bullet list>

## Out of scope

- <bullet list — be explicit about what this spec deliberately does not cover>

## Constraints

<Technical, legal, timeline, or dependency constraints that shape the approach.>

## Acceptance criteria

Numbered and independently testable — the Review Agent checks the diff against
each one directly.

1. <criterion>
2. <criterion>

## Testing needed

<Unit / integration / e2e — what must be covered before this is done.>

## Migrations needed

<None, or: describe schema/data migration and backwards-compatibility.>

## UI/UX

<Keep one line. "required" sends the merged spec to the UX Agent (label
needs-ux, added automatically when the spec PR merges) before the Dev Agent
builds it. "new screens" means it designs from the brief; "changes existing
screens" means it audits and critiques the current UI first, then refines it.
Either way the UI is built with shadcn/ui and follows DESIGN.md.>

UI/UX design: required, new screens. <which screens or components>
UI/UX design: required, changes existing screens. <which screens, and what is wrong with them now>
UI/UX design: not required. <why: CLI, API, backend or config only>
