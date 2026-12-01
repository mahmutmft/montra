# DRAFT-20: [FEATURE] Record loans and partial repayments with separate principal reporting

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 5. Suggested labels: `type:feature`, `priority:medium`, `area:backend`, `status:blocked`.
Priority rationale: Required product breadth or usability after the financial core is trustworthy.

## Context

Lending/borrowing and repayments need accurate outstanding balances without misleading income/expense totals.

## Scope

Lent/borrowed principal, counterparty history, partial/full repayment and separately classified interest/fees.

## Out of scope

Credit scoring, payment execution and automatically inferred interest rules.

## Implementation guidance

Apply approved debt policy and exact currency amounts; preserve links and auditable corrections.

## Dependencies

DRAFT-13, DRAFT-14

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Test over-repayment policy, concurrency, multi-currency restrictions and imported loan history.

## Acceptance criteria

- [ ] A-10 and equivalent borrowed-principal scenario reconcile.
- [ ] Partial/full repayment and reversal preserve correct outstanding amounts.
- [ ] Principal and interest/fees follow the approved reporting distinction.
