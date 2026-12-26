# Tasks: Automatic dependency updates

Tests come first and must fail before the code exists.

## Story 2: never disturb the roadmap (P1)

- [ ] T001 [US2] Add cases to `.github/scripts/test-roadmap.sh`: Dependabot with "Fixes", "Spec for" and "UX for", and a person with "Closes" (FR-006)
- [ ] T002 [US2] Make `normalize-prs` in `.github/scripts/roadmap.sh` skip `dependabot[bot]`

## Story 3: compiled files stay untouched (P1)

- [ ] T003 [US3] Write `.github/scripts/test-dependabot.sh`: a Dependabot change to a lock file fails, one to `ci.yml` passes, and our own compile passes
- [ ] T004 [US3] Write `.github/scripts/no-lock-edits.sh` and run it on pull requests that change workflows

## Story 1: updates arrive by themselves (P1)

- [ ] T005 [US1] Add configuration tests: every `package.json` and composite action is covered, 7 days of waiting, groups, limit of 5, exclusions, prefix `chore` (FR-001 to FR-005)
- [ ] T006 [US1] Write `.github/dependabot.yml`, then run `gh aw compile` and commit what it adds

## Finish

- [ ] T007 Confirm that no workflow of ours merges pull requests (FR-007)
- [ ] T008 Update the documents named in the plan (FR-008)
- [ ] T009 Run every script test
- [ ] T010 After the merge: look at the first weekly pull requests and note on #20 whether lock files were left alone
