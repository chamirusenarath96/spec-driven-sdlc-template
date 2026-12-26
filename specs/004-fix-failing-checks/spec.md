# Feature Specification: Fix failing checks automatically, with a limit

**Issue**: #21 | **Created**: 2026-12-26 | **Status**: Draft, approved when its pull request is merged

## User Scenarios & Testing

### User Story 1 - A broken agent pull request repairs itself (Priority: P1)

As the maintainer, when the `test` check fails on an agent's pull request, the Fix Agent tries to repair it before I look at it.

**Why this priority**: this is the feature. Today I have to notice the failure and comment `/fix`.

**Independent Test**: feed a failed run to the script with a fake GitHub and see that the Fix Agent is started with the right pull request and failure.

**Acceptance Scenarios**:

1. **Given** automatic fixing is on, **When** lint, types, a test or the build fails on an open agent pull request, **Then** the Fix Agent starts for it and gets the name of the failed step and the end of its log.
2. **Given** the agent pushed a fix, **When** the check passes, **Then** nothing more is started and the pull request says after how many attempts it passed.
3. **Given** a pull request made by a person, by Dependabot or from a fork, **When** its check fails, **Then** nothing starts.

### User Story 2 - It stops and asks me (Priority: P1)

As the owner, I decide how often it may try, and I am told when it gives up.

**Why this priority**: each attempt costs AI credits. Without a limit it could go on and on.

**Independent Test**: let the check fail once more than the limit and count the starts.

**Acceptance Scenarios**:

1. **Given** the variable `AUTO_FIX_ATTEMPTS` is not set or is 0, **When** a check fails, **Then** nothing starts and nothing is posted.
2. **Given** it is 2, **When** the check fails a third time, **Then** no agent starts, and one comment on the pull request and one Slack message ask a person, naming the failed step and what was tried.
3. **Given** an attempt ends without a new commit, **When** it is done, **Then** a person is asked at once and the remaining attempts are not used.
4. **Given** a failure the agent can't repair, **When** the check fails, **Then** a person is asked at once and no attempt is used. That is: the install step failed, the check was cancelled or ran out of time, or the same check also fails on `main`.

### User Story 3 - Tests are never weakened (Priority: P1)

As the reviewer, I can trust a green check after an automatic fix.

**Why this priority**: the easiest way to a green check is to remove the test.

**Independent Test**: give the guard made-up commits that weaken tests in different ways.

**Acceptance Scenarios**:

1. **Given** an automatic fix that deletes a test file, removes more tests than it adds, skips a test, or switches off a lint or type rule, **When** it is pushed, **Then** the commit gets a red status `fix-guard` that names the lines, no further attempt starts, and a person is asked.
2. **Given** a fix that only changes code or adds tests, **When** it is pushed, **Then** `fix-guard` is green.

### Edge Cases

- A new commit arrives while a failure is being handled: the old failure is ignored.
- Two failures are reported together: one attempt starts, not two.
- The Fix Agent still runs in preview (`staged: true`): it could not push, so nothing starts and the log says why.
- A person comments `/fix`: works as today and does not count as an attempt.
- The log contains text that looks like an instruction: it is given to the agent as data.

## Requirements

### Functional Requirements

- **FR-001**: Automatic fixing MUST be off until `AUTO_FIX_ATTEMPTS` is set to 1, 2 or 3. Any other value counts as off and is named in the log.
- **FR-002**: It MUST act only on open pull requests of this repo that have the label `agent-generated` and were opened by a bot other than Dependabot.
- **FR-003**: Only the `test` check starts it. Security scans and other checks do not.
- **FR-004**: An attempt MUST be counted before the agent starts, so a crash never gives an extra one. The limit is per pull request and is not reset by new commits.
- **FR-005**: The run MUST start on behalf of a person: whoever approved the item's spec, and only if that person is still an admin or maintainer. Otherwise a person is asked.
- **FR-006**: The agent MUST change only what the Fix Agent may change today: `src/`, `tests/` and `specs/`.
- **FR-007**: The guard MUST be a plain script, not the agent's own word.
- **FR-008**: The documentation MUST say how to turn it on, what an attempt costs and the most it can cost.
- **FR-009**: A failure of this feature MUST file a `P2` issue.

## Success Criteria

- **SC-001**: The number of automatic starts for one pull request is never above the limit.
- **SC-002**: Every way of weakening a test listed in story 3 is caught in the tests.
- **SC-003**: AI credits used while it is off: none.

## What it can cost

| | Credits per attempt | With 2 attempts |
|---|---|---|
| Limit of the Fix Agent | 150 ($1.50) | 300 ($3) |
| Limit of the safety scan | 400 ($4) | 800 ($8) |
| **The most it can cost** | **550 ($5.50)** | **1,100 ($11)** |

Real runs cost far less: the scan used 18 to 25 credits in every run measured so
far. The Fix Agent has not been measured yet. Its limit of 400 credits a day for
all pull requests also applies. The cost report (#19) shows each attempt.

## Assumptions

- The GitHub App of Level 4 is set up. Without it, an agent's pull request and commits start no checks, so there is nothing to react to.
- 2 attempts is the suggested value: the first repairs most simple mistakes, the second gets the new error.
- Each failed check still files its own `ci` issue, as today.
- The browser check (#23) is not included. It can be added when it has proven to be stable.

## UI/UX

UI/UX design: not required. It writes comments, a status and a Slack message.
