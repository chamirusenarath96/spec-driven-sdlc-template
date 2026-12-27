# Feature Specification: Production errors become issues

**Issue**: #26 | **Created**: 2026-12-27 | **Status**: Draft, approved when its pull request is merged

## User Scenarios & Testing

### User Story 1 - A new error opens one issue (Priority: P1)

As the owner, I learn about a new error in the live app from my roadmap, not from a user.

**Why this priority**: it is the reason for the feature.

**Independent Test**: give the script saved answers of the error service and a fake GitHub, and compare the issues.

**Acceptance Scenarios**:

1. **Given** the live app reports an error for the first time, **When** the workflow runs, **Then** one issue is opened with the kind of error, the page or route, how often it happened, when it was first and last seen, and a link to the details.
2. **Given** the issue, **When** I look at its labels, **Then** it is an `idea` with `bug` and `production-error`, and nothing has started.
3. **Given** an error from a preview site or a developer's computer, **When** the workflow runs, **Then** no issue is opened.

### User Story 2 - Repeats stay in one place (Priority: P1)

As the owner, I'm not flooded.

**Why this priority**: ten issues for one error are worse than none.

**Independent Test**: run the script several times with changed numbers.

**Acceptance Scenarios**:

1. **Given** an open issue for an error, **When** the error happens again, **Then** the numbers in that issue change, and no comment or second issue is added.
2. **Given** an issue that is `live`, **When** the error happens more than an hour after it was closed, **Then** the same issue is opened again as an `idea`, with one comment that it is back.
3. **Given** an issue that is `dropped`, **When** the error happens again, **Then** it stays closed.
4. **Given** more than five new errors in one run, **When** the workflow runs, **Then** the five that happened most often get an issue. The others are named in the run's summary and follow in later runs.

### User Story 3 - Nothing private gets out (Priority: P1)

As the owner of a public repo, my users' data never shows up in an issue.

**Why this priority**: an issue in a public repo can be read and copied at once.

**Independent Test**: put names, addresses, keys and links into a made-up error and search the issue for them.

**Acceptance Scenarios**:

1. **Given** an error whose message or address holds personal data or a key, **When** the issue is written, **Then** it contains neither the message nor the address, only the kind of error and the route with placeholders, such as `/orders/[id]`.
2. **Given** the app reports an error, **When** I look at the error service, **Then** there is no IP address, cookie, form content or user name.

### User Story 4 - Off until I set it up (Priority: P1)

As someone who starts from the template, I need no account to use it.

**Why this priority**: a new service must be a choice.

**Independent Test**: run the starter's checks and the workflow without any setting.

**Acceptance Scenarios**:

1. **Given** no settings, **When** the app runs, **Then** it sends nothing anywhere.
2. **Given** no settings, **When** the workflow is due, **Then** it ends with the notice "Not set up" and no failure.
3. **Given** the settings are there but wrong, **When** the workflow runs, **Then** it files one `P2` issue that says what to check.

### Edge Cases

- The error service can't be reached: nothing is changed, and the failure issue is filed once, not on every run.
- The kind of error contains strange characters or an @mention: it is replaced by "Unknown error".
- A route can't be told from the data: the issue says "Unknown place".
- The same error gets a new number in the error service: that is a new issue. A person can close it as a duplicate.
- Somebody edits the issue: only the block written by the workflow is updated.

## Requirements

### Functional Requirements

- **FR-001**: The issue MUST contain only the facts of story 1, scenario 1, each checked against a fixed form. The error message and stack trace MUST NOT be copied.
- **FR-002**: Each issue MUST carry a hidden mark with the number of the error. Only marks in issues written by the workflow's own account count.
- **FR-003**: Filing MUST NOT use AI, and MUST NOT add another status than `idea`.
- **FR-004**: The key for the error service MUST be a repo secret that can only read errors. It is never part of the app.
- **FR-005**: The starter MUST NOT collect personal data by default, and MUST NOT record screens.
- **FR-006**: The workflow MUST run every 6 hours and by hand.
- **FR-007**: The documentation MUST name what is stored, where, for how long, how to delete it, and that a project may have to mention the service in its privacy notice.

## Success Criteria

- **SC-001**: The same error never has two open issues.
- **SC-002**: In the tests, no personal data or key from a made-up error reaches an issue.
- **SC-003**: AI credits used: none.

## Cost

| | Per month |
|---|---|
| Sentry, free plan | $0: one user, 5,000 errors, kept for 30 days ([pricing](https://sentry.io/pricing/)) |
| Sentry, Team plan | $29, **if the free plan can't be read by the workflow**: the pricing page lists "API & third-party integrations" only from this plan on, the [API docs](https://docs.sentry.io/api/auth/) name no limit |
| Actions, public repo | $0 |
| Actions, private repo | About 120 minutes of the plan's own |

## Changes after approval

Agreed with the owner on 2026-12-27, after Sentry's pages could be read:

- **No number of users.** [Sentry counts visitors who are not signed in by their IP address](https://docs.sentry.io/platforms/javascript/guides/nextjs/enriching-events/identify-user/), which story 3 forbids to send.
- **It may need the Team plan**, see the costs. The feature stays off until somebody sets it up.

## Assumptions

- **Merging this spec accepts Sentry as a new, optional service** that sees the errors of the live app. A project can leave it out.
- Fixing goes the normal way: a maintainer adds `ready-for-spec`. With #24 built, the short path for bugs is used.
- Only the optional Next.js starter reports errors. Other stacks can report to the same service with its own guide.
- An alert within minutes comes from Sentry's own email, not from this workflow.

## UI/UX

UI/UX design: not required. No screen of the app changes.
