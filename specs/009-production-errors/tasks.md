# Tasks: Production errors become issues

Tests come first and must fail before the code exists.

## Before anything else

- [ ] T001 Confirm the open points of the plan's research on Sentry's own pages. Stop and ask if one changes a requirement or a cost

## Stories 1 to 3: one issue per error, nothing private (P1)

- [ ] T002 [US1] Write `test-production-errors.sh` with saved answers and a fake `gh`: new error, other environment, six new errors, unknown place, strange kind of error (FR-001, FR-003)
- [ ] T003 [US2] Add cases: numbers changed, nothing changed, back after `live`, `dropped` stays, text edited by a person, look-alike mark (FR-002, SC-001)
- [ ] T004 [US3] Add cases with a name, an email address, a key and a full link in every field of the error (SC-002)
- [ ] T005 Write `production-errors.sh` until T002 to T004 pass

## Story 4: off until I set it up (P1)

- [ ] T006 [US4] Add cases: no settings, wrong key, service not reachable (one failure issue, not one per run)
- [ ] T007 [US4] Create `production-errors.yml` (FR-004, FR-006), and add the label to `setup-labels.yml`
- [ ] T008 [US4] Write starter tests with a fake receiver: nothing sent without the setting; with it, no IP address, cookie, form content or user (FR-005)
- [ ] T009 [US4] Add error reporting to the starter until T008 passes

## Finish

- [ ] T010 Add the test to `scripts-test.yml` and `CLAUDE.md`, and update the documents named in the plan (FR-007)
- [ ] T011 Run every script test and the starter's checks
