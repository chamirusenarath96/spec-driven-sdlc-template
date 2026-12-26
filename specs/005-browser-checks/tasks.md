# Tasks: Try the app in a browser and attach pictures

Tests come first and must fail before the code exists.

## Story 1: the app is tried like a person would (P1)

- [x] T001 [US1] Add cases to `.github/scripts/test-app-checks.sh`: no `test:browser`, app did not change, passing, failing, app that does not start (FR-002)
- [x] T002 [US1] Add the command `browser` to `app-checks.sh` until T001 passes
- [x] T003 [US1] Add Playwright and browser tests of both pages to the starter, at both widths (FR-004)
- [x] T004 [US1] Add the job `browser` to `ci.yml`, with a video of failures kept for 7 days (FR-001, FR-003)
- [x] T005 [US1] In a throwaway copy, break the page so that only a browser notices, and record the result in the pull request (SC-001)

## Story 2: I see the screens in the pull request (P1)

- [x] T006 [US2] Write `.github/scripts/test-pr-pictures.sh`: comment text, update instead of repeat, look-alike comment, test without a picture, false PNG, too large, too many, bad file name, two pull requests at once, clean-up of closed ones only (FR-005 to FR-007)
- [x] T007 [US2] Write `.github/scripts/pr-pictures.sh` until T006 passes, with the `vercel.json` of the branch (FR-008)
- [x] T008 [US2] Add the job `pictures` to `ci.yml` and create the clean-up workflow (FR-003, FR-010)

## Story 3: every criterion of a screen is tried (P2)

- [x] T009 [US3] Tell the Dev Agent and the Review Agent about browser tests and their names, then compile

## Finish

- [x] T010 Add the test to `scripts-test.yml` and `CLAUDE.md`, and update the documents named in the plan (FR-009)
- [x] T011 Run every script test and the starter's checks, and note how long `browser` takes (SC-002)
