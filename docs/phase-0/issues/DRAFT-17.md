# DRAFT-17: [FEATURE] Refresh reference FX rates with explicit historical reporting policy

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 4. Suggested labels: `type:feature`, `priority:medium`, `area:backend`, `status:blocked`.
Priority rationale: Required product breadth or usability after the financial core is trustworthy.

## Context

MKD reporting needs reproducible EUR/USD conversion and honest stale-data behavior.

## Scope

Select approved provider/licensing, schedule bounded fetches, retain historical provenance and apply explicit rounding/report policy.

## Out of scope

Rewriting native balances or replacing actual charged FX amounts with reference rates.

## Implementation guidance

Keep provider adapter replaceable and use source/effective dates; reject unsupported currency/rate data and surface freshness.

## Dependencies

DRAFT-14, DRAFT-02

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Test rate inversion, missing days/provider failure, duplicate delivery and aggregate-rounding examples using synthetic rates.

## Acceptance criteria

- [ ] Scheduled retries preserve one stored effective result under the selected policy.
- [ ] Actual transaction amounts and historical postings remain unchanged.
- [ ] Missing/stale rates are disclosed and rounding scenarios match approved rules.
