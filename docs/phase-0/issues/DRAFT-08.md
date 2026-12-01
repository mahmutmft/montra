# DRAFT-08: [TASK] Establish the approved application skeleton and single-owner authentication

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 1. Suggested labels: `type:chore`, `priority:high`, `area:backend`, `status:blocked`.
Priority rationale: Foundational correctness, security, required automation/MCP, or a blocking product decision.

## Context

Implementation needs an approved stack, owner isolation and real validation commands.

## Scope

After implementation approval, scaffold the selected stack, restrict enrollment, implement owner login/recovery, pin versions and configure real CI.

## Out of scope

Final finance schema, broad features, household sharing and unselected infrastructure.

## Implementation guidance

Document dependency rationale and actual setup/build/lint/typecheck/test commands; select one migration authority and restricted database access strategy.

## Dependencies

DRAFT-02, DRAFT-03, DRAFT-04, DRAFT-07

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Exercise unauthenticated/wrong-owner/revoked-session routes and the selected recovery flow; run the actual configured checks.

## Acceptance criteria

- [ ] Only the provisioned owner can access protected routes and operations.
- [ ] Public enrollment and other identities cannot access financial functionality.
- [ ] Recovery/MFA policy is verified and actual CI commands run on the PR.
- [ ] Dependencies/lockfile and security-sensitive configuration are reviewed without secrets.
