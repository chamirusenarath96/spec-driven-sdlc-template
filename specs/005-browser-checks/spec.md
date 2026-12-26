# Feature Specification: Try the app in a browser and attach pictures

**Issue**: #23 | **Created**: 2026-12-26 | **Status**: Draft, approved when its pull request is merged

## User Scenarios & Testing

### User Story 1 - The app is tried like a person would (Priority: P1)

As the maintainer, I know that the built app opens in a real browser and that its main steps work.

**Why this priority**: unit tests don't notice a page that looks fine in code and is broken in a browser.

**Independent Test**: break a page in a way only a browser notices and see the check fail.

**Acceptance Scenarios**:

1. **Given** an app with browser tests, **When** a pull request changes the app, **Then** the check `browser` builds and starts it, runs the tests in Chromium, and fails if one fails.
2. **Given** a pull request that changes only documents, specs or workflows, **When** the check runs, **Then** it passes with the notice "The app did not change".
3. **Given** a project without browser tests, **When** the check runs, **Then** it passes with the notice "No browser tests".
4. **Given** a failed test, **When** I open the run, **Then** I can download a video of it for 7 days.

### User Story 2 - I see the screens in the pull request (Priority: P1)

As the reviewer, I see the changed app on a phone and on a computer without starting it.

**Why this priority**: it saves the reviewer the most time.

**Independent Test**: give the script made-up results and pictures, and compare the comment.

**Acceptance Scenarios**:

1. **Given** a finished check, **When** I open the pull request, **Then** one comment lists each browser test, whether it passed, and its pictures at phone and computer size.
2. **Given** a new commit, **When** the check has run again, **Then** the same comment shows the new result and names the commit.
3. **Given** a pull request from a fork or from Dependabot, **When** the check has run, **Then** no comment is written, and the pictures can be downloaded from the run.
4. **Given** the pull request is closed, **When** a day has passed, **Then** its pictures are removed from the repo.

### User Story 3 - Every criterion of a screen is tried (Priority: P2)

As the reviewer, I can tell which acceptance criterion a picture belongs to.

**Why this priority**: it builds on the first two stories.

**Independent Test**: read the instructions the agents get and the starter's own tests.

**Acceptance Scenarios**:

1. **Given** a spec that changes a screen, **When** the Dev Agent builds it, **Then** it writes one browser test for each acceptance scenario of that screen, with the number of the scenario first in its name, such as "US1-2 shows the error".
2. **Given** a scenario without a browser test, **When** the Review Agent reviews the pull request, **Then** it names that scenario.
3. **Given** the starter, **When** I use it, **Then** it already has browser tests for the start page and the page for unknown addresses.

### Edge Cases

- The app does not start within a minute: the check fails and says so.
- A test takes no picture: it is listed without one.
- Something else than a real PNG, a very large file or a strange file name is in the results: it is left out and named.
- Two pull requests finish at the same time: neither loses its pictures.
- The browser can't be downloaded: the check fails and names that step.

## Requirements

### Functional Requirements

- **FR-001**: The check MUST be a job of its own called `browser`, so that `test` stays as fast as it is.
- **FR-002**: It MUST run the app's command `test:browser` against the production build. A project without that command gets the notice of story 1, scenario 3.
- **FR-003**: The job that runs the app's code MUST have a read-only token and no secrets. Another job writes the comment, and treats the results as untrusted data.
- **FR-004**: Pictures MUST be taken at 320 and 1280 pixels wide.
- **FR-005**: There MUST be one comment per pull request, updated and never repeated. Only a comment by the workflow's own account is updated.
- **FR-006**: The comment MUST say that it shows only what has a browser test.
- **FR-007**: At most 20 pictures of at most 1 MB each are shown. The comment says how many were left out.
- **FR-008**: Pictures MUST NOT start a deployment or another workflow.
- **FR-009**: The documentation MUST warn that pictures in a public repo are public, so tests use made-up data only.
- **FR-010**: When pictures can't be published, a `P3` issue is filed and the result of the check stays as it is.

## Success Criteria

- **SC-001**: A page that throws an error in the browser turns the check red.
- **SC-002**: The check takes under 5 minutes for the starter.
- **SC-003**: AI credits used: none.

## Assumptions

- No agent tries the app in this version. If scripts turn out not to be enough, that is a new item with its own cost.
- Only Chromium. Other browsers can be added in the project's own settings.
- Pictures are shown, not compared with older ones.
- `browser` does not have to pass before merging until a maintainer makes it required.
- The Dev Agent writes the browser tests but can't run them: its network does not allow downloading a browser. The check runs them on its pull request.

## UI/UX

UI/UX design: not required. No screen of the app changes; the result is a comment.
