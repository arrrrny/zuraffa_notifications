# Feature Specification: api golden gate budget + progress

**Feature Branch**: `feat/issue-51`

**Created**: 2026-12-23

**Status**: Implemented

**Input**: Issue #51 (arrrrny/zuraffa_notifications): `dart run api_summary
--check -p packages/zuraffa_notifications` was killed at a 240s step cap on a
loaded host (exit 124), so the api golden could only be verified by a retried
run at a larger budget. "Raise the step budget for `api_summary --check` from
240s to >= 600s (or make the tool emit progress so a hang can be told from slow
analysis): a single-package check should not need minutes."

## Context

`api_summary` is an external pub package (dart-lang/tools) with no progress
output and no timeout option, so neither half of the request can be fixed in
the tool. The 240s cap was a host-safety wrapper around the agent's shell step,
not a value this repository sets. What this repository *can* own is the gate
entrypoint: one script that runs the check with a budget that cannot regress to
240s and that reports progress while a member is being analyzed, used by both
the workflow and by agents instead of an ad-hoc `dart run`.

## User Scenarios & Testing

### User Story 1 - a check is never killed mid-analysis by a small budget (Priority: P1)

An agent or operator runs the api golden gate on a loaded host. The check gets
a per-member budget of at least 600 seconds, so a slow analysis finishes
instead of dying at 240s with exit 124.

**Why this priority**: this is the issue's literal ask.

**Independent Test**: run the script with `API_CHECK_TIMEOUT=240`; it refuses
before invoking `dart` (exit 2).

**Acceptance Scenarios**:

1. **Given** the gate script, **When** it runs with no budget override,
   **Then** each member check is bounded by 600s.
2. **Given** a budget override below 600, **When** the script starts,
   **Then** it exits 2 without running any check.

---

### User Story 2 - a slow check is distinguishable from a hang (Priority: P1)

While a member check runs, the script prints a heartbeat line with the elapsed
time, so an operator watching a quiet terminal knows whether analysis is still
advancing or the step is stuck.

**Why this priority**: the issue offers it as the alternative to a bigger
budget; with a bigger budget alone, a real hang would just waste 10 minutes.

**Independent Test**: run a member check whose child sleeps longer than
`API_CHECK_HEARTBEAT`; the output carries a "still running" line.

**Acceptance Scenarios**:

1. **Given** a check that outlives the heartbeat interval, **When** it is still
   running, **Then** a progress line with elapsed seconds is printed.
2. **Given** a check that finishes, **When** it ends, **Then** the final line
   reports its exit status and elapsed time.

---

### User Story 3 - CI and agents run the same entrypoint (Priority: P2)

The `api.txt golden` job of `.github/workflows/test.yml` calls the script, and
AGENTS.md points agents at it, so the budget and the progress cannot drift
between CI, local runs and agent steps.

**Why this priority**: a second inline copy of the loop is how the 240s cap
came back.

**Independent Test**: the workflow's api step invokes `scripts/api_check.sh`;
`./scripts/local_ci.sh --plan --job api` shows that step.

**Acceptance Scenarios**:

1. **Given** the workflow, **When** the api job runs, **Then** it runs the
   committed script, not an inline loop.

### Edge Cases

- A member directory without `api.txt` is skipped (nothing to compare).
- An explicitly named member without `api.txt` is a usage error (exit 2).
- No member commits a golden: the gate passes with a note (matches the old
  inline loop, which simply did nothing).
- A check that times out is reported as TIMED OUT and propagates 124.
- A failing member stops the gate (the old loop's `set -e` behavior).
- `timeout(1)` is absent (macOS): the script supervises the child itself and
  kills it at the budget.

## Requirements

### Functional Requirements

- **FR-001**: The gate MUST run `dart run api_summary --check -p <member>` for
  every member that commits an `api.txt`.
- **FR-002**: The per-member budget MUST default to 600s and MUST NOT be
  accepted below 600s (exit 2, naming issue #51).
- **FR-003**: The gate MUST print a progress line at least every
  `API_CHECK_HEARTBEAT` seconds (default 30) while a member check runs.
- **FR-004**: The gate MUST report each member's verdict with its elapsed time,
  and a timeout MUST be reported as such (exit 124).
- **FR-005**: The workflow's api job MUST invoke the script instead of an
  inline loop.
- **FR-006**: AGENTS.md MUST state the >= 600s budget and how to wrap the gate
  in a host timeout without re-introducing the 240s cap.

### Key Entities

- **Member**: a `packages/<name>/` directory carrying a committed `api.txt`.
- **Budget**: the per-member wall-clock allowance, 600s minimum.
- **Heartbeat**: the interval between progress lines.

## Success Criteria

### Measurable Outcomes

- **SC-001**: `API_CHECK_TIMEOUT=240 scripts/api_check.sh` exits 2 and invokes
  no check.
- **SC-002**: A member check that outlives one heartbeat interval prints at
  least one "still running (<n>s elapsed)" line.
- **SC-003**: The workflow's api step is `./scripts/api_check.sh` (one line,
  no inline loop).
- **SC-004**: `dart test -j 2 test/unit/test_api_check_script_test.dart` is
  green and covers FR-001..FR-004.

## Assumptions

- The 240s cap lives outside this repository (the agent's host-safety wrapper),
  so the repository-side contract is the script's own budget plus the
  AGENTS.md instruction; the wrapper itself is not editable here.
- `api_summary` 1.3.1 is the latest release and exposes no progress or timeout
  option, so progress is emitted by the wrapper.
- The api golden is currently red on master for an unrelated reason (the main
  package declares `zuraffa_core ^8.0.0-dev.58` while `api.txt` was written at
  `^8.0.0-dev.60`); that stale golden is out of this feature's scope and is
  reported, not fixed, by the implementing PR.
