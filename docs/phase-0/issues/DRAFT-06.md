# DRAFT-06: [TASK] Inventory Google Sheets history and define reconciliation checkpoints

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 0 discovery. Suggested labels: `type:chore`, `priority:high`, `area:docs`, `status:blocked`.
Priority rationale: Foundational correctness, security, required automation/MCP, or a blocking product decision.

## Context

Historical financial data must survive migration; the actual workbook has not been inspected.

## Scope

With approved private read access/export, inventory tabs, formulas, IDs, dates, accounts, transfers, debts, expectations and balance checkpoints.

## Out of scope

Editing the Sheet, importing production data, public sample uploads and final schema design.

## Implementation guidance

Obtain a private owner-approved sample; retain source provenance and distinguish calculated balances from transaction records.

## Dependencies

DRAFT-01

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Use a redacted representative sample; verify totals and identify transfer pairs, duplicate candidates and timezone ambiguity.

## Acceptance criteria

- [ ] A mapping inventory covers every source tab and identifies missing/ambiguous data.
- [ ] Per-account/currency checkpoints and opening-balance strategy are owner-reviewed.
- [ ] Conflicts are listed without silently adjusting balances or erasing rows.
