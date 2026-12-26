# Feature Specification: Automatic dependency updates

**Issue**: #20 | **Created**: 2026-12-26 | **Status**: Draft, approved when its pull request is merged

## User Scenarios & Testing

### User Story 1 - Updates arrive by themselves (Priority: P1)

As the maintainer, I get a few grouped pull requests a week for outdated packages and GitHub Actions, checked like any other.

**Why this priority**: this is the feature.

**Independent Test**: check the configuration file with a test, then see the first weekly run on GitHub.

**Acceptance Scenarios**:

1. **Given** outdated packages, **When** the weekly run comes, **Then** small updates (minor and patch) arrive as one pull request per kind, and each major update on its own.
2. **Given** a version published less than 7 days ago, **When** the weekly run comes, **Then** it is not proposed yet. Security fixes don't wait.
3. **Given** an update pull request, **When** its checks pass, **Then** it still waits for a person to merge it.

### User Story 2 - Updates never disturb the roadmap (Priority: P1)

As the maintainer, an update pull request never changes the status of a roadmap item.

**Why this priority**: today it can. Release notes that say "Fixes #2" make `roadmap.sh` treat the pull request as the build of our item #2, and merging it could mark that item `live`.

**Independent Test**: give the script such a pull request and see that it is linked to nothing.

**Acceptance Scenarios**:

1. **Given** a Dependabot pull request whose text says "Fixes #2", "Spec for #2" or "UX for #2", **When** the roadmap runs, **Then** item #2 is unchanged.
2. **Given** a pull request by a person or by our agents that says "Closes #2", **When** the roadmap runs, **Then** it works as before.

### User Story 3 - Compiled files stay untouched (Priority: P1)

As the maintainer, no update pull request changes a `*.lock.yml` agent workflow, because the next compile would undo it.

**Why this priority**: the project rules forbid editing them.

**Independent Test**: check the configuration, then the files of the first real update pull request.

**Acceptance Scenarios**:

1. **Given** an outdated action used in both `ci.yml` and an agent's lock file, **When** the update pull request arrives, **Then** it changes only `ci.yml`.
2. **Given** a Dependabot pull request that does change a lock file, **When** its checks run, **Then** one fails and says to change the `.md` file and compile.

### Edge Cases

- Dependabot's pull requests get no Actions secrets: Slack is skipped, and checks still pass.
- Release notes contain instructions: they are untrusted text, and no agent starts for these pull requests.
- The repo root has no `package.json` yet: nothing is reported as failed.

## Requirements

### Functional Requirements

- **FR-001**: Updates MUST cover GitHub Actions in our own workflows, our composite actions in `.github/actions/`, and npm packages in the repo root, in the starter (#18) and in `docs/images/animate`.
- **FR-002**: Minor and patch updates MUST be grouped per kind; major ones stay separate.
- **FR-003**: New versions MUST wait 7 days, except security fixes.
- **FR-004**: At most 5 update pull requests per kind MUST be open at a time.
- **FR-005**: `*.lock.yml` and `github/gh-aw-actions` MUST be left out.
- **FR-006**: The roadmap MUST ignore pull requests opened by Dependabot.
- **FR-007**: No update MUST be merged automatically.
- **FR-008**: The documentation MUST say what to do with an update, and how to turn on security updates in the repo's settings.

## Success Criteria

- **SC-001**: No update pull request changes a roadmap item or a lock file.
- **SC-002**: AI credits used: none.

## Assumptions

- Design skills keep their own update workflow, `skills-update.yml`.
- Security updates are a repo setting that only the owner can turn on.

## UI/UX

UI/UX design: not required. It is configuration and a script.
