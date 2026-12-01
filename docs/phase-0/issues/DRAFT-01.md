# DRAFT-01: [TASK] Adopt reviewed Phase 0 requirements and project context

Status: documentation prepared in this PR; owner acceptance pending. This remains a planning reference, not a GitHub issue. Assignee: unassigned.
Phase: 0. Suggested labels: `type:chore`, `priority:high`, `area:docs`.
Priority rationale: Foundational correctness, security, required automation/MCP, or a blocking product decision.

## Context

The repository is still an engineering template. Adopt only owner-reviewed Phase 0 material through the issue-first workflow.

## Scope

Add the approved product/rule/decision/research/roadmap documents and replace PROJECT_CONTEXT placeholders with verified state.

## Out of scope

Application scaffolding, package installation, SQL/schema, live integrations and unapproved settings changes.

## Implementation guidance

Use this bundle as the candidate patch; record accepted decisions and unresolved gates explicitly. Use the real issue number in a branch once published.

## Dependencies

None; owner review/publication approval is still required.

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Check internal links, approved-versus-proposed wording and consistency against the owner decisions; inspect the documentation-only diff.

## Acceptance criteria

- [ ] All approved owner constraints appear consistently in the adopted documents.
- [ ] No unverified provider choice or unavailable command is presented as finalized/working.
- [ ] The PR links this issue and documents review, validation and remaining risks.
