# DRAFT-14: [FEATURE] Build durable source-event ingestion and exception recovery

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 4. Suggested labels: `type:feature`, `priority:high`, `area:backend`, `status:blocked`.
Priority rationale: Foundational correctness, security, required automation/MCP, or a blocking product decision.

## Context

Reliable automation requires durable validation, replay control and visible failures.

## Scope

Source attribution, staging/quarantine, idempotency, queue consumers, retry/dead-letter/replay controls and reconciliation state.

## Out of scope

Assuming delivery guarantees from HTTP success or auto-discarding heuristic duplicates.

## Implementation guidance

Use the approved job platform and ledger commands; retain minimal redacted provenance. Scope device/source permissions and account mapping server-side.

## Dependencies

DRAFT-04, DRAFT-13

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Inject transport/consumer/database failures and stale leases; prove a failed event can recover without a second posting.

## Acceptance criteria

- [ ] Commit-before-ack crash and lost response never duplicate a financial effect.
- [ ] Changed-payload key reuse conflicts; uncertain duplicates remain reviewable.
- [ ] Failures and overdue work are visible and safely replayable.
