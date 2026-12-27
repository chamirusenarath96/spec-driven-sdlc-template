# Tasks: Remember lessons from reviews

Tests come first and must fail before the code exists.

## Story 1: a repeated correction becomes a proposal (P1)

- [x] T001 [US1] Write the collect cases of `test-lessons.sh` with a fake `gh`: all three kinds of comments, bot, person without write access, pull request not merged, comments of a closed proposal (FR-003)
- [x] T002 [US1] Write `lessons.sh collect` until T001 passes, with the comments marked as untrusted (FR-004)
- [x] T003 [US1] Write the skill `/lessons`: two pull requests, opposite opinions, orders in comments, what is never proposed, prefer a test or linter, report (FR-001, FR-005)

## Story 3: the list stays short (P1)

- [x] T004 [US3] Write the check cases: empty list, 20 and 21 lessons, 200 and 201 characters, one number, the same number twice, a number that is not a merged pull request, over 5,000 characters (FR-006, SC-001, SC-002)
- [x] T005 [US3] Write `lessons.sh check` until T004 passes, and add it to `ci.yml`

## Story 2: agents read the lessons (P1)

- [x] T006 [US2] Add a case: every agent's instructions and `CLAUDE.md` name `docs/LESSONS.md` and say that the project rules win
- [x] T007 [US2] Create the empty list and add the line to each agent until T006 passes, then compile (FR-002, FR-007)

## Finish

- [x] T008 Add the test to `scripts-test.yml`, and update the documents named in the plan
- [x] T009 Run every script test
