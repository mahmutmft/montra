# DRAFT-10: [FEATURE] Add accounts, payment instruments and manual transaction history

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 2. Suggested labels: `type:feature`, `priority:high`, `area:frontend`, `status:blocked`.
Priority rationale: Foundational correctness, security, required automation/MCP, or a blocking product decision.

## Context

The usable core must support cash/manual correction and distinct funding sources without double-counting cards.

## Scope

Accounts/instruments, native-currency history, manual income/expense/transfer entry, filters and linked correction flows.

## Out of scope

Automatic external capture, offline posting and public multi-user registration.

## Implementation guidance

Use ledger commands, owner authorization and clear pending/posted/rejected states. Keep restricted accounts distinct from liquid unrestricted accounts.

## Dependencies

DRAFT-09

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Exercise manual cash/transfer/correction journeys, source selection, duplicate submission and restricted account display.

## Acceptance criteria

- [ ] Cash and bank operations post once with correct native balances.
- [ ] A linked debit card does not add a second independent balance.
- [ ] History exposes transfers/corrections without inflating income/expenses.
- [ ] Offline entry cannot report a successful financial posting.
