# DRAFT-13: [FEATURE] Add idempotent transaction write tools to Montra MCP

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 3. Suggested labels: `type:feature`, `priority:high`, `area:backend`, `status:blocked`.
Priority rationale: Foundational correctness, security, required automation/MCP, or a blocking product decision.

## Context

Conversational transaction capture must enforce the same financial rules as the web app.

## Scope

Income/expense/transfer tools, structured validation, stable operation responses and approved routine-versus-review write policy.

## Out of scope

Autonomous balance editing, external payment execution and unsupported future-domain tools.

## Implementation guidance

Enforce server-side capabilities and idempotency; resolve ambiguous account/amount before posting. Do not depend on host confirmation UI for permission.

## Dependencies

DRAFT-12, DRAFT-09

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Compare web/MCP results for identical synthetic commands; test replay, concurrent requests and prompt-injection text in merchant data.

## Acceptance criteria

- [ ] ChatGPT can post a permitted transaction and receives a traceable operation ID.
- [ ] Read-only grants cannot write; repeated calls have one financial effect.
- [ ] Malformed, ambiguous and revoked requests do not change balances.
