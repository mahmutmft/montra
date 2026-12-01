# DRAFT-03: [TASK] Prove Supabase Auth compatibility with the intended ChatGPT MCP client

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 1 gate. Suggested labels: `type:chore`, `priority:high`, `area:backend`, `status:blocked`.
Priority rationale: Foundational correctness, security, required automation/MCP, or a blocking product decision.

## Context

Supabase may consolidate identity, but its OAuth server is beta and standard scopes do not express financial write permission.

## Scope

In an approved isolated sandbox, test actual ChatGPT discovery, PKCE, registration, resource/audience, refresh, grants and revocation; compare Auth0 if required.

## Out of scope

Production onboarding, real financial data, finalized schema and automatically selecting a second identity provider.

## Implementation guidance

Requires separate execution/provisioning/dependency approval. Use synthetic tools and explicit owner/client grants; reject wrong-audience tokens rather than relax verification.

## Dependencies

DRAFT-01, DRAFT-02

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Record sanitized metadata/results; exercise denied consent, reconnect, token refresh, grant removal and direct-API bypass attempts.

## Acceptance criteria

- [ ] Evidence covers the exact account/client surface and a permitted synthetic read/write.
- [ ] Read-only, revoked, expired, wrong-audience and wrong-owner cases are rejected.
- [ ] Resource binding and refresh work under current client requirements, or a concrete incompatibility is documented.
- [ ] Recommendation compares beta/security acceptance, cost and an established alternative.
