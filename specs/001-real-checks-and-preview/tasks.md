# Tasks: Real tests, build and preview site

Tests come first and must fail before the code exists.

## Story 1: a green check means something (P1)

- [x] T001 [US1] Write `.github/scripts/test-app-checks.sh` with fake apps: all good; lint, types, test or build broken; no `test` command; zero tests; no app; root app wins over the starter; numbers are right (FR-001 to FR-004)
- [x] T002 [US1] Write `.github/scripts/app-checks.sh` until T001 passes
- [x] T003 [US1] Use it in `.github/workflows/ci.yml`, keep the check name `test`, and add both scripts and workflows to `scripts-test.yml`

## Story 2: start with a working app (P2)

- [x] T004 [US2] Create `starters/nextjs` following `ux.md`, with a test of the page, the error page and the not-found page (FR-005)
- [x] T005 [US2] Add cases to `test-app-checks.sh`: copy works, `starters/` is removed, nothing is overwritten (FR-006)
- [x] T006 [US2] Write `.github/scripts/use-starter.sh` until T005 passes
- [x] T007 [US2] Run the command in a throwaway copy, then all four checks; look at the page at 320 px and desktop width, in light and dark, and use it by keyboard only

## Story 3: see it before merging (P3)

- [x] T008 [US3] Add tests: production success, production failure, preview ignored, address that is not `https://` refused (FR-007)
- [x] T009 [US3] Rewrite `.github/workflows/deploy.yml` to report Vercel's events, with a `P1` issue on failure and no new secret (FR-008)

## Finish

- [x] T010 Update the documents named in the plan (FR-009)
- [x] T011 Break lint, types, a test and the build once each in a throwaway copy and record the results in the pull request (SC-001)
- [x] T012 Run every script test
