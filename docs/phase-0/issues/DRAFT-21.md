# DRAFT-21: [FEATURE] Apply verified student meal allowance, expiry and holiday rules

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 5. Suggested labels: `type:feature`, `priority:high`, `area:backend`, `status:blocked`.
Priority rationale: Foundational correctness, security, required automation/MCP, or a blocking product decision.

## Context

Meal funds are restricted and require policy-driven scheduling without contaminating available personal funds.

## Scope

Implement only approved effective policy, calendar/holiday exceptions, allowances, eligible spending and unused-fund expiry.

## Out of scope

Invented policy amounts, unverified feeds and retroactive silent rule changes.

## Implementation guidance

Version policy by effective date, identify one logical allowance/expiry occurrence and use the ledger/job boundaries.

## Dependencies

DRAFT-02, DRAFT-14

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Exercise A-11/A-14, end-of-day boundaries, DST, holidays, manual exception and imported restricted history.

## Acceptance criteria

- [ ] Restricted funds never enter unrestricted totals.
- [ ] Allowance/expiry retries and missed-run catch-up create one effect.
- [ ] Official working-day/holiday and policy-change examples match the approved source.
