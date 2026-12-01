# DRAFT-12: [FEATURE] Connect ChatGPT to Montra MCP with authorized read tools

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 3. Suggested labels: `type:feature`, `priority:high`, `area:backend`, `status:blocked`.
Priority rationale: Foundational correctness, security, required automation/MCP, or a blocking product decision.

## Context

ChatGPT is the primary conversational interface and must arrive immediately after the usable core.

## Scope

Deploy the selected authenticated MCP adapter and balances/history/monthly-report tools, plus grant management and operational visibility.

## Out of scope

Embedded chatbot, administrative Supabase MCP and arbitrary database query tools.

## Implementation guidance

Use the proven OAuth route, least-privilege domain reads and shared services; test the owner exact client surface, not just a protocol simulator.

## Dependencies

DRAFT-03, DRAFT-11

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Perform real connection/discovery/read, refresh, reconnect and revocation checks with sanitized evidence.

## Acceptance criteria

- [ ] The intended ChatGPT client connects and reads reconciled synthetic/account data under the owner grant.
- [ ] Wrong-user/client/audience and revoked access are rejected.
- [ ] No SQL/admin tool or bypass to financial data is exposed.
