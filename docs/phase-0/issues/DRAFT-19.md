# DRAFT-19: [FEATURE] Track expected income and confirm partial receipts without duplication

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 5. Suggested labels: `type:feature`, `priority:high`, `area:backend`, `status:blocked`.
Priority rationale: Foundational correctness, security, required automation/MCP, or a blocking product decision.

## Context

Forecast income must stay outside actual balances until receipt.

## Scope

Expected-income lifecycle, partial/complete receipt, linked actual income, cancellation and approved overpayment policy.

## Out of scope

Counting forecasts as funds and guessing ambiguous bank/expectation matches.

## Implementation guidance

Use a single transactional confirmation command and stable receipt identity; reconcile overlapping manual/provider confirmations.

## Dependencies

DRAFT-13, DRAFT-14

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Test concurrent receipt confirmation, changed amounts, ambiguous candidates and receipt reversal.

## Acceptance criteria

- [ ] A-07 passes for partial and repeated confirmation.
- [ ] Cancellation and overpayment follow owner-approved policy.
- [ ] Forecast remainder and actual income are distinguishable in reports.
