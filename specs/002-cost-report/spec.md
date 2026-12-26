# Feature Specification: Cost and progress report per item and month

**Issue**: #19 | **Created**: 2026-12-26 | **Status**: Draft, approved when its pull request is merged

## User Scenarios & Testing

### User Story 1 - What did this item cost? (Priority: P1)

As the owner, I open a roadmap issue and see what each agent run for it cost, and the total.

**Why this priority**: it replaces reading run logs by hand.

**Independent Test**: feed saved logs of finished runs to the script and compare the result.

**Acceptance Scenarios**:

1. **Given** an agent run for an item has ended, **When** the report runs, **Then** the issue has one cost comment with the date, agent, agent credits, safety scan credits and total, linked to the run.
2. **Given** the comment exists, **When** another run ends, **Then** the same comment is updated, and no second one is added.
3. **Given** the same run is processed twice, **When** I look at the comment, **Then** the run is counted once.
4. **Given** a run whose cost can't be read, **When** the report runs, **Then** it shows "unknown", never 0.

### User Story 2 - What did this month cost, and what did I get? (Priority: P2)

As the owner, once a month I see the total, the split by agent and by item, and which items went live.

**Why this priority**: it needs the same data as story 1.

**Independent Test**: feed a made-up month of runs and items to the script and compare the report.

**Acceptance Scenarios**:

1. **Given** a finished month, **When** the 1st of the next month comes, **Then** one report issue shows that month: total credits and dollars, per agent, per item, items that went live, and items open in each status.
2. **Given** runs that can't be linked to an item, **When** the report is made, **Then** they are on their own line and in the total.
3. **Given** the report issue exists, **When** a new month is added, **Then** the same issue is updated with the newest month on top.
4. **Given** Slack is set up, **When** the monthly report is made, **Then** a short version goes to the main channel.

### User Story 3 - Spending stays private unless I choose (Priority: P1)

As the owner of a public repo, my spending is not posted unless I turn it on.

**Why this priority**: the project rules keep budgets out of public issues.

**Independent Test**: run the script for a public repo with and without the setting.

**Acceptance Scenarios**:

1. **Given** a public repo without the setting, **When** a run ends or a month passes, **Then** nothing is posted anywhere and the log says how to turn it on.
2. **Given** `COST_REPORT` is `on`, **When** a run ends, **Then** the report works as in a private repo.
3. **Given** a private repo with `COST_REPORT` set to `off`, **When** a run ends, **Then** nothing is posted.

### Edge Cases

- A run was started again: each attempt cost credits, so each is counted.
- A run was skipped or stopped before the agent began: it cost nothing and is left out.
- Text an agent wrote looks like a cost line: it is ignored.
- Someone else writes a comment that looks like the cost comment: it is ignored.
- Logs older than GitHub keeps them (90 days by default): "unknown".

## Requirements

### Functional Requirements

- **FR-001**: After each run of the six agents, the item's cost comment MUST be created or updated.
- **FR-002**: Costs MUST come from the values the workflow itself records, not from text an agent can write.
- **FR-003**: An item MUST be linked only through the issue number the run was started with, or through the run's pull request (`Closes #`, `Spec for #`, `UX for #`). Otherwise the run is "not linked", never guessed.
- **FR-004**: Only a comment or issue written by the workflow's own account MUST be updated.
- **FR-005**: The monthly report MUST cover the previous calendar month in UTC and can also be started by hand for a chosen month.
- **FR-006**: Dollars MUST be credits × $0.01, marked as list price: a plan's included credits may already cover them.
- **FR-007**: A public repo MUST post only with `COST_REPORT=on`. A private one posts unless it is `off`.
- **FR-008**: A failing report MUST file a `P3` issue and MUST NOT affect any agent.

## Success Criteria

- **SC-001**: For the three measured runs in `docs/COSTS.md` with a known split, the script gives the same totals (81, 33 and 62 credits, rounded).
- **SC-002**: The parts add up to the monthly total exactly.
- **SC-003**: AI credits used: none.

## Assumptions

- One credit is $0.01, as in `docs/COSTS.md`.
- Only the agents in this repo are counted, not Copilot or Claude used elsewhere.
- Run logs on a public repo can be read by anyone already. This feature does not change that.

## UI/UX

UI/UX design: not required. It writes a comment, an issue and a Slack message.
