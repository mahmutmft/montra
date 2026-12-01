# DRAFT-16: [FEATURE] Implement a repeatable Sheets migration with owner-reviewed reconciliation

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 4. Suggested labels: `type:feature`, `priority:high`, `area:backend`, `status:blocked`.
Priority rationale: Foundational correctness, security, required automation/MCP, or a blocking product decision.

## Context

Existing history must move without changing balances or duplicating computed/source records.

## Scope

Mapping, dry-run report, source provenance, staged import, duplicate-safe re-run, cutover checkpoint and rollback/rebuild plan.

## Out of scope

Silent reconciliation adjustments, destructive source edits and importing without an owner-approved discrepancy report.

## Implementation guidance

Preserve native amounts, dates, transfer links, debt/expectation history and restricted classification; stage unsupported domain records until their reviewed import path exists.

## Dependencies

DRAFT-06, DRAFT-14

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Run synthetic and approved private sample imports twice; simulate failure/restart; verify rebuild and final owner checkpoint.

## Acceptance criteria

- [ ] Source row coverage and per-account/currency totals reconcile or block cutover with explicit discrepancies.
- [ ] Re-import adds no financial effects.
- [ ] Original source export and approved mapping are retained privately.
- [ ] Domain history is preserved even when final posting awaits later capabilities.
