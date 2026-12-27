# Tasks: Short path for bugs

Tests come first and must fail before the code exists.

## Story 1: a bug gets one page (P1)

- [x] T001 [US1] Write the page cases of `test-bug-path.sh`: complete, one part missing, no agreed behaviour, over 60 lines, extra plan file, a normal spec (FR-002, story 3 scenario 2)
- [x] T002 [US1] Write `bug-path.sh check-page` until T001 passes, and `bug-template.md`
- [x] T003 [US1] Add the form `bug.yml` with the labels `idea` and `bug` and the note on security problems
- [x] T004 [US1] Add the short path to the Research Agent, with "ask, don't guess" (FR-001, FR-007)

## Story 2: the fix is proven (P1)

- [x] T005 [US2] Write the proof cases: test fails on old code, passes on old code, no test, not a bug, browser test, app does not start, no app code changed (FR-005, FR-006, SC-001)
- [x] T006 [US2] Write `bug-path.sh proof` until T005 passes
- [x] T007 [US2] Add the job `bug-proof` to `ci.yml`: it checks changed bug pages, then proves the fix
- [x] T008 [US2] Tell the Dev Agent to write the failing test first and to work without a plan (FR-004)

## Story 3: big things don't slip through (P2)

- [x] T009 [US3] Tell the Research Agent when to stop and ask for a full spec, then compile

## Finish

- [x] T010 Add the test to `scripts-test.yml` and `CLAUDE.md`, and update the documents named in the plan
- [x] T011 In a throwaway copy of the starter, break a page, fix it with and without a real test, and record both results in the pull request
- [x] T012 Run every script test
