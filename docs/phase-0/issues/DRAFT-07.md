# DRAFT-07: [TASK] Configure Montra engineering-template conventions and merge checks

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 1 setup. Suggested labels: `type:chore`, `priority:high`, `area:docs`, `status:blocked`.
Priority rationale: Foundational correctness, security, required automation/MCP, or a blocking product decision.

## Context

The guide names main, required labels are absent, and master is unprotected.

## Scope

Correct approved template text; configure agreed labels/board/rules; confirm ownership, license, security contact and reviewer policy.

## Out of scope

Invented build commands, application dependencies and bypassing reviewer/check requirements.

## Implementation guidance

Inspect current settings before writes. Retain master unless explicitly changed. Use the existing label taxonomy and a workable solo-owner review policy.

## Dependencies

DRAFT-01

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Inspect settings and test a failing required check; confirm read-only Actions permissions and no secrets exposed to untrusted PR code.

## Acceptance criteria

- [ ] Branch naming/documentation agree with the actual default branch.
- [ ] Approved labels/settings exist and checklist completion has evidence.
- [ ] A failing configured required check blocks the agreed test PR.
- [ ] Security contact and license decisions are recorded or explicitly unresolved.
