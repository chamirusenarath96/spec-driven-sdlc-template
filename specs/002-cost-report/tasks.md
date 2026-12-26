# Tasks: Cost and progress report per item and month

Tests come first and must fail before the code exists.

## Foundation

- [ ] T001 Save shortened logs in `.github/scripts/fixtures/costs/`: normal run, stopped run, no cost, two different numbers, agent text that imitates a cost line. Remove names, addresses and tokens
- [ ] T002 Write parsing tests in `.github/scripts/test-costs.sh` (FR-002, SC-001)
- [ ] T003 Write the parsing in `.github/scripts/costs.sh` until T002 passes

## Story 3: private unless I choose (P1)

- [ ] T004 [US3] Test the four combinations of public or private with `COST_REPORT` on, off and unset (FR-007)
- [ ] T005 [US3] Write that check. It runs before anything is posted

## Story 1: cost per item (P1)

- [ ] T006 [US1] Test: new comment, updated comment, same run twice, second attempt, unknown cost, a look-alike comment by someone else, item found by number, by pull request, or not at all (FR-001, FR-003, FR-004)
- [ ] T007 [US1] Write the comment part in `costs.sh`
- [ ] T008 [US1] Create `.github/workflows/cost-report.yml` with a `P3` failure issue (FR-008)

## Story 2: cost per month (P2)

- [ ] T009 [US2] Test: totals add up, runs not linked, empty month, first and last second of a month, newest month on top (FR-005, FR-006, SC-002)
- [ ] T010 [US2] Write the monthly report, its schedule and the Slack message

## Finish

- [ ] T011 Add the test to `scripts-test.yml` and update the documents named in the plan
- [ ] T012 Run every script test
