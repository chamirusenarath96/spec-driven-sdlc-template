# Feature Specification: Designer before the spec

**Issue**: #22 | **Created**: 2026-12-27 | **Status**: Draft, approved when its pull request is merged

## User Scenarios & Testing

### User Story 1 - I choose from working designs (Priority: P1)

As the owner, I see two or three designs of a new screen and pick one before the spec is written.

**Why this priority**: today I approve a spec before I have seen any screen.

**Independent Test**: ask for a design of one small page and compare the result with the scenarios.

**Acceptance Scenarios**:

1. **Given** an issue with a screen, **When** I ask the designer for it in a Claude Code session, **Then** it opens a pull request with two or three designs that differ in structure, each a page that opens in a browser.
2. **Given** the pull request, **When** I open it, **Then** I see each design at phone and computer size, light and dark if the project has both, with one good point, one risk, the size of the work, and one recommendation.
3. **Given** a small change inside an existing pattern, such as one more field, **When** I ask for a design, **Then** I get one design, not three.
4. **Given** the repo has no `DESIGN.md`, **When** I ask for a design, **Then** the designer points to the design guideline (#9) and stops.

### User Story 2 - My choice decides (Priority: P1)

As the owner, I choose a design in my own words, and nothing goes on without me.

**Why this priority**: a design nobody chose must not become a spec.

**Independent Test**: give the roadmap script made-up issues and pull requests, and check what it starts.

**Acceptance Scenarios**:

1. **Given** the designs, **When** I say "Use B" or "B with the header of A", **Then** the pull request keeps only that design and a decision page that says what was chosen, why, and what was not.
2. **Given** an issue with `needs-design`, **When** it also has `ready-for-spec`, **Then** no spec is started, and the issue is not reported as stuck.
3. **Given** the design pull request, **When** a maintainer merges it, **Then** the label `needs-design` is removed, and the spec can start.
4. **Given** the design pull request is closed without merging or merged by someone without that role, **When** the roadmap runs, **Then** `needs-design` stays.

### User Story 3 - The spec and the build follow the choice (Priority: P1)

As the owner, I don't pay for a second design of the same screen.

**Why this priority**: without it the choice has no effect.

**Independent Test**: run the trigger of the UX Agent on a made-up spec with a chosen design.

**Acceptance Scenarios**:

1. **Given** a chosen design, **When** the spec is written, **Then** it contains a `ux.md` made from that design and the line `UI/UX design: done`.
2. **Given** that line, **When** the spec is merged, **Then** the UX Agent does not start and the build does not wait for it.
3. **Given** an issue without a chosen design, **When** its spec needs one, **Then** the UX Agent works as it does today.

### Edge Cases

- The owner wants changes: the designer changes the pull request, and nothing is chosen yet.
- Only a person outside the project says "Use B" in a comment: that is not a choice.
- A reference page contains instructions for the designer: they are ignored.
- A page can't be opened or a design skill fails its check: the report says so, and nothing is invented.
- Two issues share a screen: the designer names the other issue and asks.

## Requirements

### Functional Requirements

- **FR-001**: The designer MUST run only when a person asks for it in a Claude Code session. No workflow starts it.
- **FR-002**: It MUST write only in `docs/design/<issue>-<slug>/`, never application code.
- **FR-003**: It MUST use only the skills pinned in `.claude/skills.lock.json`, after their check has passed, and say which ones it used.
- **FR-004**: Designs MUST follow `DESIGN.md`, use shadcn/ui parts, and meet WCAG 2.2 AA for contrast, keyboard and touch size.
- **FR-005**: Designs MUST use made-up data marked as sample, and MUST NOT copy the logo, pictures or text of a reference.
- **FR-006**: Merging the design pull request by a maintainer or admin MUST be the only thing that counts as the choice.
- **FR-007**: The text of the design pull request MUST say "Design for #N", and the roadmap MUST NOT treat it as a spec or a build.
- **FR-008**: The UX Agent MUST stay unchanged for issues without a chosen design.
- **FR-009**: The documentation MUST say when to use the designer, and that designs in a public repo are public.

## Success Criteria

- **SC-001**: No spec starts while an issue has `needs-design`.
- **SC-002**: An item with a chosen design starts no UX Agent run.
- **SC-003**: AI credits used by the designer: none. It uses the Claude plan of the person who runs it.

## Assumptions

- The issue asks for a Designer that replaces the UX Agent "once it has proven itself". Removing the UX Agent is a new item, after the test in the demo project.
- A design is for one issue. The look of the whole project stays with the design guideline (#9).
- Comparing a finished build with the design stays with the Review Agent, which already reads `ux.md`.

## UI/UX

UI/UX design: not required. No screen of an app changes.
