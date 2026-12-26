# Feature Specification: Real tests, build and preview site

**Issue**: #18 | **Created**: 2026-12-26 | **Status**: Draft, approved when its pull request is merged

## User Scenarios & Testing

### User Story 1 - A green check means something (Priority: P1)

As the maintainer, when a pull request is green I know the app was linted, type-checked, tested and built.

**Why this priority**: every other feature that relies on checks needs this.

**Independent Test**: break one thing at a time (lint, type, test, build) and see the check fail each time.

**Acceptance Scenarios**:

1. **Given** an app, **When** a pull request breaks lint, types, a test or the build, **Then** the `test` check fails and its log names the step.
2. **Given** an app without a `test` command, or with no tests, **When** the check runs, **Then** it fails and says so.
3. **Given** a repo with no app and no starter, **When** the check runs, **Then** it passes with the notice "No app yet: nothing was tested".
4. **Given** a finished run, **When** the Slack message is sent, **Then** it shows the real numbers of tests passed and failed, and the coverage.

### User Story 2 - Start with a working app (Priority: P2)

As someone starting a project, I run one command and have a small app with tests that already pass.

**Why this priority**: without an app, story 1 has nothing to check.

**Independent Test**: run the command in a copy of the template, then run all checks.

**Acceptance Scenarios**:

1. **Given** a new project, **When** I run `bash .github/scripts/use-starter.sh nextjs`, **Then** the app is in the repo root, `starters/` is gone, and lint, types, tests and build pass.
2. **Given** a repo root that already has a `package.json`, or another file the starter would overwrite, **When** I run the command, **Then** it changes nothing and names the files.
3. **Given** a project with another stack, **When** I delete `starters/`, **Then** nothing else breaks.

### User Story 3 - See it before merging (Priority: P3)

As the reviewer, I open a link in the pull request and use the changed app.

**Why this priority**: useful at once, but it needs an account outside GitHub.

**Independent Test**: connect a project to Vercel and open a pull request.

**Acceptance Scenarios**:

1. **Given** a repo connected to Vercel, **When** a pull request is opened or updated, **Then** it shows a link to a site with that change.
2. **Given** a repo connected to Vercel, **When** a production deployment succeeds or fails, **Then** Slack gets its result and address, and a failure files a `P1` issue.
3. **Given** a repo that is not connected, **When** I merge, **Then** no message claims that something was deployed.

### Edge Cases

- A pull request from a fork: checks run without secrets.
- The lock file does not match `package.json`: the install step fails.
- A preview deployment fails: the pull request shows it, and no `P1` issue is filed.

## Requirements

### Functional Requirements

- **FR-001**: The `test` check MUST run `lint`, `typecheck`, `test` and `build` from the app's `package.json`, and fail if one fails or is missing.
- **FR-002**: The check MUST use the app in the repo root, else the starter in `starters/nextjs`, else give the notice of story 1, scenario 3. It is one check with the same name, `test`, so branch protection keeps working.
- **FR-003**: The check MUST report passed, failed and total tests, coverage and duration, read from the test tool's own output.
- **FR-004**: A run in which zero tests ran MUST fail.
- **FR-005**: The starter MUST have one page and at least one test of it.
- **FR-006**: The command MUST copy the starter to the repo root without overwriting any file.
- **FR-007**: `deploy.yml` MUST report only deployments that really happened, and MUST NOT say "deployed" when none did.
- **FR-008**: No new secret MUST be needed.
- **FR-009**: The documentation MUST explain the command, how to connect Vercel, how to use another stack, and how to undo a bad deployment.

## Success Criteria

- **SC-001**: Each of the four kinds of breakage turns the check red.
- **SC-002**: From a new copy of the template to a passing app takes one command.
- **SC-003**: The check finishes in under 5 minutes for the starter.
- **SC-004**: AI credits used: none.

## Assumptions

- The starter is Next.js, because the agents already build with shadcn/ui. It is optional, so the template still fixes no stack.
- Vercel's free plan is for personal, non-commercial projects. A commercial one needs a paid plan or another host.
- `perf.yml` keeps its placeholders. Real measurements need a real app, so that is a separate item.
- Trying the app in a browser is #23.

## UI/UX

UI/UX design: required, new screens. One starter page, designed in [ux.md](ux.md) and approved together with this spec, so no UX Agent run is needed.
