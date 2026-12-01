# DRAFT-18: [FEATURE] Categorize transactions using rules with auditable owner correction

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 4. Suggested labels: `type:feature`, `priority:medium`, `area:backend`, `status:blocked`.
Priority rationale: Required product breadth or usability after the financial core is trustworthy.

## Context

Automation should reduce repetitive categorization while preserving financial authority.

## Scope

Merchant/source rules, precedence, uncertain-result review, and corrected-category audit/history.

## Out of scope

Embedded chatbot, autonomous balance changes and an unapproved AI provider dependency.

## Implementation guidance

Start deterministic; only add optional model suggestions after explicit provider/privacy evaluation. Preserve manual corrections against unwanted reclassification.

## Dependencies

DRAFT-14

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Test conflicting rules, unknown merchants, malicious merchant text, corrections and job replay.

## Acceptance criteria

- [ ] Known rules categorize consistently and expose provenance.
- [ ] Uncertain cases remain reviewable and owner corrections persist.
- [ ] Category jobs cannot change posted financial amounts or balances.
