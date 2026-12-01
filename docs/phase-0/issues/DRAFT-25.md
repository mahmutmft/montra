# DRAFT-25: [TASK] Prove backup recovery, security controls and reconciled production cutover

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 6. Suggested labels: `type:chore`, `priority:high`, `area:backend`, `status:blocked`.
Priority rationale: Foundational correctness, security, required automation/MCP, or a blocking product decision.

## Context

An authoritative financial record needs recovery evidence and reviewed access boundaries.

## Scope

Approve RPO/RTO/retention, independent export, restore runbook, grant/key review, final reconciliation and cutover/rollback drill.

## Out of scope

Claiming security from scanners alone, testing restoration on production destructively and silently accepting data loss.

## Implementation guidance

Use an approved isolated restore target, account for stored objects/configuration, prevent replay of notifications/jobs after restore, and reconcile source catch-up.

## Dependencies

DRAFT-16, DRAFT-21, DRAFT-24, DRAFT-26

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Restore from selected backup/export, replay controlled source catch-up, verify no duplicate jobs/transactions, and perform access-control review.

## Acceptance criteria

- [ ] A restore drill meets approved targets and verifies ledger/history/provenance.
- [ ] Owner/MCP/device/job permissions and secret handling are reviewed.
- [ ] Cutover preserves original exports and approved native balance checkpoints.
- [ ] Required checks pass and the owner accepts remaining documented limitations before release.
