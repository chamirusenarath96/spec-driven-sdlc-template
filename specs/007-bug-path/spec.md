# Feature Specification: Short path for bugs

**Issue**: #24 | **Created**: 2026-12-27 | **Status**: Draft, approved when its pull request is merged

## User Scenarios & Testing

### User Story 1 - A bug gets one page, not a full spec (Priority: P1)

As the owner, I describe what is broken and get one page to approve.

**Why this priority**: a full spec for a small fix costs more to write and to read than the fix.

**Independent Test**: check made-up bug pages with the script, one complete and one with a part missing.

**Acceptance Scenarios**:

1. **Given** a new issue, **When** I choose "Bug", **Then** the form asks what happens, what should happen, how to reproduce it and where, and the issue starts as an `idea` with the label `bug`.
2. **Given** an issue with `bug`, **When** a maintainer adds `ready-for-spec`, **Then** the Research Agent writes one file, `spec.md`, of at most 60 lines, without a plan or task list.
3. **Given** that page, **When** I read it, **Then** it says what happens, what should happen, how to reproduce it, where the expected behaviour was agreed, the likely cause, and how the test will prove the fix.
4. **Given** it is not clear what should happen, **When** the agent works on it, **Then** it asks me and adds `waiting-for-you`.

### User Story 2 - The fix is proven (Priority: P1)

As the reviewer, I see that the new test fails without the fix.

**Why this priority**: a test that also passes on the broken code proves nothing.

**Independent Test**: run the check on made-up projects with a good test, a test that proves nothing, and no test.

**Acceptance Scenarios**:

1. **Given** a pull request that closes a `bug` issue, **When** its tests are run on the old code, **Then** the check `bug-proof` passes if they fail there, and names the tests that failed.
2. **Given** the tests also pass on the old code, **When** the check runs, **Then** it fails and says that the test does not prove the fix.
3. **Given** no test was added or changed, **When** the check runs, **Then** it fails and says so.
4. **Given** any other pull request, **When** the check runs, **Then** it passes with the notice "Not a bug fix".

### User Story 3 - Big things don't slip through (Priority: P2)

As the owner, new behaviour still needs a full spec.

**Why this priority**: otherwise "bug" becomes the way around the rules.

**Independent Test**: check a made-up bug page that names no agreed behaviour.

**Acceptance Scenarios**:

1. **Given** a "bug" that asks for new behaviour, **When** the agent works on it, **Then** it writes nothing, says why, and asks me to remove the label `bug` for a full spec.
2. **Given** a bug page without the place where the behaviour was agreed, **When** its pull request is checked, **Then** the check fails and names the missing part.

### Edge Cases

- The bug can't be reproduced: the agent says what it tried and asks. It does not guess a fix.
- An issue filed by a failed workflow also has `bug`: it starts nothing by itself. If a maintainer adds `ready-for-spec`, it takes the short path.
- The bug is only visible in a browser: the proof uses the browser tests.
- The old code does not even start with the new test: the check passes, and says that it failed before a test ran, so the reviewer looks closer.
- The fix is only in a workflow or a script outside the app: the check gives the notice "No app code changed", and the pull request shows the failing test by hand.
- A security problem: the form says not to describe it in a public issue, and links to GitHub's private reporting.

## Requirements

### Functional Requirements

- **FR-001**: The label `bug` MUST decide which path an issue takes. Without it, everything stays as it is.
- **FR-002**: A bug page MUST carry the line `**Type**: Bug` and the six parts of story 1, scenario 3. A script checks this on every pull request.
- **FR-003**: Approval MUST stay the same: a person approves the page once, and a person merges the fix.
- **FR-004**: The Dev Agent MUST write the failing test first, then the smallest fix. Other problems it finds become new issues.
- **FR-005**: `bug-proof` MUST keep the pull request's tests, put all other files of the app back to the version before the pull request, and run the changed tests.
- **FR-006**: `bug-proof` MUST run with a read-only token and no secrets. From the pull request's text it takes only issue numbers.
- **FR-007**: The limits on credits MUST NOT be raised.

## Success Criteria

- **SC-001**: A test that proves nothing turns `bug-proof` red.
- **SC-002**: The Research Agent writes one file for a bug instead of three or more.
- **SC-003**: The new checks use no AI credits.

## Cost

| | Credits |
|---|---|
| Full spec, last measured run | 62 ($0.62) |
| Bug page | Not measured. It writes less, but instructions and files are still read, so expect less than a full spec, not nearly nothing |
| Fix | Not measured. Limits as today |

## Assumptions

- This fits the project rules as they are: fixes that restore agreed behaviour don't need a full spec (principle I), and a bug fix needs a test that fails without it (principle III).
- "Agreed" means a spec, a document, or an existing test. A page that crashes is always a bug.
- `bug-proof` does not have to pass before merging until a maintainer makes it required.

## UI/UX

UI/UX design: not required. No screen of an app changes.
