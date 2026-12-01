# DRAFT-11: [FEATURE] Show a reconciled financial dashboard with separate fund states

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 2. Suggested labels: `type:feature`, `priority:high`, `area:frontend`, `status:blocked`.
Priority rationale: Foundational correctness, security, required automation/MCP, or a blocking product decision.

## Context

The owner needs a trustworthy overview before conversational and ingestion expansion.

## Scope

Native balances, explicitly converted MKD total, monthly income/expenses, categories, expected/restricted placeholders and automation health.

## Out of scope

Invented historical rates, counting expectations as funds and advanced forecasts.

## Implementation guidance

Apply the approved rate and pending policies; disclose missing/stale rates instead of silently guessing. Show unavailable automation clearly.

## Dependencies

DRAFT-10

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Compare displayed totals with ledger checkpoints; test absent rates, DST month boundaries, restricted funds and pending holds.

## Acceptance criteria

- [ ] A-08 and A-13 produce explicit correct totals and rate context.
- [ ] Meal funds and expected income never inflate unrestricted available funds.
- [ ] Transfers are excluded from monthly income/expense totals.
- [ ] Report boundaries use Europe/Skopje.
