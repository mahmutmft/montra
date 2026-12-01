# DRAFT-22: [FEATURE] Track budgets and subscriptions with payment matching

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 5. Suggested labels: `type:feature`, `priority:medium`, `area:frontend`, `status:blocked`.
Priority rationale: Required product breadth or usability after the financial core is trustworthy.

## Context

Planned obligations and spending limits should help the owner without manufacturing payments.

## Scope

Monthly/category budgets, recurring subscription occurrences, upcoming payments, matching and alert thresholds.

## Out of scope

Posting an expense solely because a schedule became due and executing subscription payments.

## Implementation guidance

Separate planned occurrences from confirmed transactions; define category/refund and timezone policy in reports.

## Dependencies

DRAFT-13, DRAFT-14

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Test changed/canceled subscriptions, missing/late payment, DST and partial/refund cases.

## Acceptance criteria

- [ ] Recurring obligations stay pending until matched/confirmed.
- [ ] Duplicate matching cannot post or attribute payment twice.
- [ ] Budget calculations exclude transfers and use approved category/refund rules.
