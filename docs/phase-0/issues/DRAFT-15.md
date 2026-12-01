# DRAFT-15: [FEATURE] Integrate manual cash Shortcuts and verified Apple Pay capture

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 4. Suggested labels: `type:feature`, `priority:high`, `area:backend`, `status:blocked`.
Priority rationale: Foundational correctness, security, required automation/MCP, or a blocking product decision.

## Context

Cash entry is manual, while verified Wallet events should flow automatically where supported.

## Scope

Adapt the existing manually invoked cash Shortcut and only the tested Wallet contexts to the ingestion contract.

## Out of scope

Unsupported banks/cards, silent currency guessing and offline financial writes.

## Implementation guidance

Preserve event identity across retries, use revocable narrow credentials, quarantine incomplete events, and document coverage and cutover from Sheets.

## Dependencies

DRAFT-05, DRAFT-14

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Run the approved device scenarios against ingestion and compare with statement/export checkpoints; verify current cash Shortcut behavior.

## Acceptance criteria

- [ ] Manual cash invocation and supported Wallet capture each post to the correct account once.
- [ ] Unsupported/incomplete events are visible without guessed postings.
- [ ] Retry, revoked credential and overlapping-source cases are handled.
