# DRAFT-02: [TASK] Resolve financial policy and release-boundary decisions

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 0. Suggested labels: `type:chore`, `priority:high`, `area:docs`, `status:blocked`.
Priority rationale: Foundational correctness, security, required automation/MCP, or a blocking product decision.

## Context

Approved invariants leave policy details that can change accounting results and release expectations.

## Scope

Resolve D-01 through D-07 and D-12; document pending/available funds, FX, refunds, loans, meal rules, time and retention.

## Out of scope

Final SQL schema, production policy automation and invented meal/provider rules.

## Implementation guidance

Use synthetic scenarios A-01 through A-17. Obtain authoritative meal rules and distinguish unanswered questions from accepted defaults.

## Dependencies

DRAFT-01

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Walk through balances, transfer fees, partial receipts, DST and expiry examples with explicit expected results.

## Acceptance criteria

- [ ] Owner-reviewed definitions cover every financial scenario or mark its precise blocking question.
- [ ] V1 includes agreed MCP and reliable-automation outcomes with an explicit minimum scope.
- [ ] No policy claim is inferred from a UI label or an unverified provider.
