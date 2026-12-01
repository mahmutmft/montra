# DRAFT-05: [TASK] Verify Apple Pay Shortcut payload and source coverage on the owner device

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 1 gate. Suggested labels: `type:chore`, `priority:high`, `area:backend`, `status:blocked`.
Priority rationale: Foundational correctness, security, required automation/MCP, or a blocking product decision.

## Context

Official documentation establishes a Wallet tap trigger but not the payload or completeness for the owner cards.

## Scope

Execute the approved device matrix, capture redacted fields and failure behavior, and compare observed events with authoritative records.

## Out of scope

Bank credential scraping, real production integration and promising unsupported card/online/watch coverage.

## Implementation guidance

Requires device cooperation and separate test authorization. Use a narrow test credential, stable delivery IDs, and an explicit test event/purchase plan.

## Dependencies

DRAFT-01, DRAFT-03

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Run the integration-feasibility matrix, including lost response and re-fired trigger; compare event count/amounts against the source.

## Acceptance criteria

- [ ] Device/iOS/card contexts and observed fields are recorded without credentials.
- [ ] Missing/duplicate/declined/refund/network cases and unsupported contexts are classified.
- [ ] The report states whether reliable unattended capture is feasible and what reconciliation is needed.
