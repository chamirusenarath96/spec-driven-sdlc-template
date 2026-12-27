# Feature Specification: Split a big idea into ordered issues

**Issue**: #25 | **Created**: 2026-12-27 | **Status**: Draft, approved when its pull request is merged

## User Scenarios & Testing

### User Story 1 - One description becomes a list (Priority: P1)

As the owner, I describe a product or a large feature once and get a short, ordered list of small items.

**Why this priority**: it is the part that takes the most thought by hand.

**Independent Test**: check made-up lists with the script, good ones and broken ones.

**Acceptance Scenarios**:

1. **Given** a description, **When** I run `/split-idea` in a Claude Code session, **Then** a pull request proposes one plan file with 2 to 20 items. Each has a title, what is needed, known constraints, priority, order and what it needs first.
2. **Given** something important is unclear, **When** the command runs, **Then** it asks me at most five questions before it writes the list.
3. **Given** an issue that already covers an item, open or closed, **When** the list is made, **Then** the item points to that issue and says why, instead of proposing a new one.
4. **Given** a plan with a circle, an unknown reference, two equal titles or a missing part, **When** its pull request is checked, **Then** the check fails and names the item.

### User Story 2 - I accept, then the issues appear (Priority: P1)

As the owner, no issue is created until I agree.

**Why this priority**: issues are the roadmap, and only I decide what goes on it.

**Independent Test**: run the script with a fake GitHub, twice, and count the issues.

**Acceptance Scenarios**:

1. **Given** the pull request, **When** it is open or closed without merging, **Then** no issue is created.
2. **Given** I merge it, **When** the workflow has run, **Then** each new item is one issue with the label `idea`, its priority, and its `Needs first` and `Order` lines with real issue numbers.
3. **Given** the workflow runs again, or stopped half-way, **When** it is started again, **Then** only missing issues are created, never a second one.
4. **Given** the issues exist, **When** I open the plan's pull request, **Then** one comment lists every item with its issue.

### Edge Cases

- Someone opened an issue with the same title in the meantime: it is used, not repeated, and the comment says so.
- An item is removed from the plan later: its issue stays. Only a person drops issues.
- An item is changed in the plan later: its issue stays as it is, because the issue is the source from then on.
- The repo is public: the command says that everybody can read the plan and asks before it writes business details.
- The description is small enough for one issue: the command says so and proposes a normal feature request.

## Requirements

### Functional Requirements

- **FR-001**: The command MUST run only when a person starts it in a Claude Code session. It writes only the plan file, on a branch.
- **FR-002**: Creating issues MUST be done by a plain workflow without AI, after the plan is on the main branch.
- **FR-003**: New issues MUST start as `idea`. The workflow MUST NOT add another status label or start an agent.
- **FR-004**: Each created issue MUST carry a hidden mark with the plan and the item, so that it is found again.
- **FR-005**: An existing issue MUST NOT be changed.
- **FR-006**: The text of the plan MUST be treated as untrusted: no @mention notifies anyone, and lines that belong to the roadmap are written by the workflow only.
- **FR-007**: At most 20 issues per plan. A larger idea is split into several plans.
- **FR-008**: Each item SHOULD be small enough for one spec and one pull request, and give something that can be tried.
- **FR-009**: A failed run MUST file a `P2` issue, and it can be started again by hand.

## Success Criteria

- **SC-001**: Running the workflow twice creates no second issue.
- **SC-002**: No issue is created without a merged plan.
- **SC-003**: AI credits used: none. The command uses the Claude plan of the person who runs it.

## Assumptions

- Whoever may merge to the main branch may accept a plan. Because new issues are only an `idea`, a wrong one costs nothing but closing it.
- Plans stay in the repo as a record of the decision. Status is only in the issues.
- Streams are not proposed. A person adds them.

## UI/UX

UI/UX design: not required. No screen of an app changes.
