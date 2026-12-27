# Tasks: Designer before the spec

Tests come first and must fail before the code exists.

## Story 2: my choice decides (P1)

- [x] T001 [US2] Add cases to `test-roadmap.sh`: `needs-design` holds `ready-for-spec` without a question; "Design for #N" merged by a maintainer removes the label; closed, or merged by someone else, keeps it; that text is no spec and no build (FR-006, FR-007, SC-001)
- [x] T002 [US2] Change `roadmap.sh` until T001 passes, and add the label to `setup-labels.yml`

## Story 3: the spec and the build follow the choice (P1)

- [x] T003 [US3] Write `test-ux-needed.sh`: `required`, `not required`, `done`, label `ux-required`, UX already started (FR-008, SC-002)
- [x] T004 [US3] Move the decision out of `agent-ux-trigger.yml` into `ux-needed.sh` until T003 passes
- [x] T005 [US3] Tell the Research Agent to use a chosen design, write `ux.md` from it and the line `UI/UX design: done`, then compile

## Story 1: I choose from working designs (P1)

- [x] T006 [US1] Write `designer.md`: steps, limits, skills, checks and report (FR-001 to FR-005)
- [x] T007 [US1] Write `docs/design/README.md` and the decision page `_decision.md`
- [x] T008 [US1] Write the manual check of stories 1 and 3 for the demo project into `docs/TESTING_WORKFLOWS.md`

## Finish

- [x] T009 Add the test to `scripts-test.yml` and `CLAUDE.md`, and update the documents named in the plan (FR-009)
- [x] T010 Run every script test
