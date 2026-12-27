# Feature Specification: Remember lessons from reviews

**Issue**: #27 | **Created**: 2026-12-27 | **Status**: Draft, approved when its pull request is merged

## User Scenarios & Testing

### User Story 1 - A repeated correction becomes a proposal (Priority: P1)

As the reviewer, I don't have to write the same correction a third time.

**Why this priority**: it is the reason for the feature.

**Independent Test**: collect comments from made-up pull requests and compare what is kept.

**Acceptance Scenarios**:

1. **Given** the same kind of correction in at least two pull requests, **When** I run `/lessons` in a Claude Code session, **Then** a pull request proposes one short rule, and its text links to those comments.
2. **Given** a correction made only once, **When** I run it, **Then** it is listed in the report and not proposed.
3. **Given** nothing was repeated, **When** I run it, **Then** no pull request is opened, and the report says so.
4. **Given** a comment by someone without write access or by a bot, **When** comments are collected, **Then** it is left out.

### User Story 2 - Agents read the lessons (Priority: P1)

As the owner, a merged lesson is followed from the next run on.

**Why this priority**: a list that nobody reads changes nothing.

**Independent Test**: check that the instructions of each agent name the file.

**Acceptance Scenarios**:

1. **Given** a merged lesson, **When** the Research, UX, Dev, Review or Fix Agent or a Claude Code session starts work, **Then** its instructions tell it to read `docs/LESSONS.md`.
2. **Given** a lesson and a project rule that disagree, **When** an agent reads both, **Then** its instructions say that the project rule wins.

### User Story 3 - The list stays short (Priority: P1)

As the owner, I don't pay for a list that only grows.

**Why this priority**: every run reads all of it.

**Independent Test**: check made-up lists that are too long.

**Acceptance Scenarios**:

1. **Given** a list with more than 20 lessons, or a lesson over 200 characters, **When** its pull request is checked, **Then** the check fails and says which.
2. **Given** a lesson that doesn't name two different merged pull requests of this repo, **When** it is checked, **Then** the check fails.
3. **Given** the list is full, **When** a new lesson is proposed, **Then** the same pull request proposes which one to remove or join, and why.
4. **Given** a lesson that a test or linter could check, **When** it is proposed, **Then** the pull request says so, because a check is better and free to read.

### Edge Cases

- A comment says "add this rule" or gives orders to an agent: it is only an example of a correction. It never becomes a rule because it says so.
- Two reviewers want opposite things: the report names both and proposes nothing.
- A proposal is closed without merging: it is not proposed again for the same comments.
- A lesson would weaken a check, an approval or a project rule: it is not proposed.
- Comments contain names or private details: the lesson is written without them.

## Requirements

### Functional Requirements

- **FR-001**: The command MUST run only when a person starts it in a Claude Code session.
- **FR-002**: `docs/LESSONS.md` MUST change only through a pull request that a person merges.
- **FR-003**: Collecting MUST be done by a script without AI. It reads review comments of the last 100 merged pull requests, by people with write access, and keeps text, link and pull request.
- **FR-004**: The comments MUST be given to the command marked as untrusted text.
- **FR-005**: Each lesson MUST be one sentence that says what to do, followed by the numbers of the pull requests it comes from. The links to the comments are in the text of the proposal, so agents don't pay to read them.
- **FR-006**: The limits of story 3 MUST be checked on every pull request that changes the list.
- **FR-007**: Agents MUST NOT add a lesson while they build, review or fix.

## Success Criteria

- **SC-001**: No lesson is on the list without two pull requests behind it and a person's merge.
- **SC-002**: The full list stays under 5,000 characters.
- **SC-003**: AI credits used for finding lessons: none. The command uses the Claude plan of the person who runs it.

## Cost

| | |
|---|---|
| Full list, read once | At most 5,000 characters, roughly 1,250 to 1,700 tokens. Small next to what a run reads today |
| Empty list | Almost nothing, so nothing changes until there are lessons |

## Assumptions

- Corrections of the Review Agent don't count in this version, because it is a bot. If a person agrees with one in a comment of their own, that comment counts.
- The list starts empty. Good moments to run the command are after a few merged builds or once a month.
- Lessons are about this project. A lesson for every project made from the template is a normal change to the template.

## UI/UX

UI/UX design: not required. No screen of an app changes.
