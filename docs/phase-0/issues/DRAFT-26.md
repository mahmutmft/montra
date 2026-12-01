# DRAFT-26: [FEATURE] Extend Montra MCP to expected income, loans and repayments

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 5. Suggested labels: `type:feature`, `priority:high`, `area:backend`, `status:blocked`.
Priority rationale: Foundational correctness, security, required automation/MCP, or a blocking product decision.

## Context

ChatGPT must manage the later financial domains once their validated operations exist.

## Scope

Expose expectation reads/receipt confirmation and loan/repayment reads/writes with the same owner/client capabilities and audit trail.

## Out of scope

Duplicated domain logic, tools advertised before implementation and unrestricted debt/balance editing.

## Implementation guidance

Reuse established commands and permission policy; return stable linked operation IDs and ask for unresolved financial ambiguity.

## Dependencies

DRAFT-13, DRAFT-19, DRAFT-20

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Run actual target-client scenarios for partial receipt, duplicate confirmation, repayment, ambiguous reference and revoked capability.

## Acceptance criteria

- [ ] ChatGPT confirms a partial receipt and records repayment through existing commands.
- [ ] Replay and read-only/revoked-grant cases match web/API behavior.
- [ ] Tool metadata accurately describes pending versus posted effects and supported domains.
