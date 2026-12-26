# Tasks: Fix failing checks automatically, with a limit

Tests come first and must fail before the code exists.

## Story 2: it stops and asks me (P1)

- [x] T001 [US2] Write `.github/scripts/test-auto-fix.sh`: every row of "Order of the decision" in the plan, all values of `AUTO_FIX_ATTEMPTS`, two failures together, a look-alike comment, a crash after counting (FR-001 to FR-004, SC-001)
- [x] T002 [US2] Write the decision in `.github/scripts/auto-fix.sh` until T001 passes
- [x] T003 [US2] Test and write the question to a person: one comment and one Slack message, only once

## Story 3: tests are never weakened (P1)

- [x] T004 [US3] Test the guard with made-up commits: deleted test file, fewer tests, `.skip`, `.only`, `.todo`, `eslint-disable`, `@ts-ignore`, `@ts-nocheck`, `@ts-expect-error`, a harmless fix, added tests, a moved test file (SC-002)
- [x] T005 [US3] Write the guard and its commit status (FR-007)

## Story 1: a broken pull request repairs itself (P1)

- [x] T006 [US1] Test: the approver is found, has lost the role, or is unknown (FR-005)
- [x] T007 [US1] Let `roadmap.sh` give the approver of an item, and use it
- [x] T008 [US1] Add the second trigger, the failure log and the repair rules to `agent-fix.md` and its persona, then compile (FR-006)
- [x] T009 [US1] Create `.github/workflows/auto-fix.yml` with a `P2` failure issue (FR-009)

## Finish

- [x] T010 Add the test to `scripts-test.yml` and `CLAUDE.md`, and update the documents named in the plan (FR-008)
- [x] T011 Run every script test
