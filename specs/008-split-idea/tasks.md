# Tasks: Split a big idea into ordered issues

Tests come first and must fail before the code exists.

## Story 1: one description becomes a list (P1)

- [x] T001 [US1] Write the check cases of `test-plan-issues.py`: good plan, circle, unknown reference, equal titles, missing part, 1 and 21 items, bad priority (FR-007)
- [x] T002 [US1] Write `plan-issues.py check` until T001 passes
- [x] T003 [US1] Write the skill `/split-idea`: read existing issues first, ask at most five questions, warn on a public repo, size of an item, stop when one issue is enough (FR-001, FR-008)

## Story 2: I accept, then the issues appear (P1)

- [x] T004 [US2] Write the create cases with a fake `gh`: labels, real numbers in `Needs first`, existing issue linked and unchanged, same title found, second run, run that stopped half-way, look-alike mark written by someone else, @mention, roadmap lines inside an item's text (FR-003 to FR-006, SC-001)
- [x] T005 [US2] Write `plan-issues.py create` until T004 passes, with the comment that lists the issues
- [x] T006 [US2] Create `plan-issues.yml`: check on pull requests with a read-only token, create after a merge, start by hand, `P2` issue on failure (FR-002, FR-009, SC-002)

## Finish

- [x] T007 Add the test to `scripts-test.yml` and `CLAUDE.md`, write `docs/plans/README.md`, and update the documents named in the plan
- [x] T008 Run every script test
