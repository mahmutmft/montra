# DRAFT-23: [FEATURE] Deliver scheduled reports and actionable automation/spending alerts

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 5. Suggested labels: `type:feature`, `priority:medium`, `area:backend`, `status:blocked`.
Priority rationale: Required product breadth or usability after the financial core is trustworthy.

## Context

The owner needs scheduled summaries and visible financial/automation exceptions.

## Scope

Approved report schedules, unusual-spend rule thresholds, failed-job alerts and explicitly selected notification channels.

## Out of scope

Unapproved messages to third parties, leaking sensitive details and autonomous balance modification.

## Implementation guidance

Select channel/privacy preferences before sending; separate financial unusualness from provider/data outages and suppress retry spam.

## Dependencies

DRAFT-17, DRAFT-18, DRAFT-19, DRAFT-21, DRAFT-22

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Test repeated schedule execution, channel failure, redaction, thresholds and recovery/deduplication.

## Acceptance criteria

- [ ] Reports declare period/rate basis and reconcile with ledger totals.
- [ ] Retries do not duplicate scheduled deliveries beyond documented provider limitations.
- [ ] Failed automation produces actionable status and the approved notification behavior.
