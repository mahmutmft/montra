# DRAFT-09: [FEATURE] Design and implement the reviewed exact-money ledger command boundary

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 1. Suggested labels: `type:feature`, `priority:high`, `area:backend`, `status:blocked`.
Priority rationale: Foundational correctness, security, required automation/MCP, or a blocking product decision.

## Context

All financial entry points need deterministic, atomic, auditable posting.

## Scope

First review schema/command design, then implement exact amounts, balanced entries, transfers, idempotency, corrections and audit attribution.

## Out of scope

Implementing schema before separate design approval, unrestricted table writes and financial UI breadth.

## Implementation guidance

Choose transactional invariants and privilege boundaries; verify restricted direct/RPC access and concurrency. All adapters must call these commands.

## Dependencies

DRAFT-02, DRAFT-08

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Test rollback after an intended first transfer leg, serialization/concurrency, exact precision boundaries and ledger/projection reconciliation.

## Acceptance criteria

- [ ] A-01 through A-05, A-09 and A-12 pass on real PostgreSQL.
- [ ] Concurrent retries create one effect and conflicting payload reuse fails.
- [ ] No direct API or privileged-job path can silently bypass command validation.
- [ ] Schema/migrations and amount limits are approved before implementation.
