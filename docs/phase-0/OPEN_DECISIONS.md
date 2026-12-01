# Open product and architecture decisions

Prepared 2026-12-01. Every item below is open. Proposed defaults are recommendations, not approved behavior. Owner answers can be recorded in later review; this bundle does not require immediate answers to finish Phase 0 drafting.

| ID | Decision / information needed | Proposed direction | Must resolve before |
| --- | --- | --- | --- |
| D-01 | Available balance, holds, negative balances and overdrafts | Show posted/pending/available separately; subtract accepted pending outgoing commitments once | Core financial contract |
| D-02 | Reporting-rate provider, historical coverage, refresh cadence, stale-rate policy, rounding and aggregation | Keep actual FX separate from reference valuation; version rate choices; expose stale data | Currency reporting |
| D-03 | Pending-to-posted matching, refund report period, split/category corrections | Explicit lifecycle and linked corrections; review ambiguous matches | Transaction implementation |
| D-04 | Partial/overpaid expected income, cancellation and loan interest/fees | Linked receipts; separate principal from interest; owner resolves ambiguity | Forecast/debt implementation |
| D-05 | Meal provider, official allowance/expiry/eligibility policy, calendar and exceptions | Version effective policy; preserve restricted accounting even before full automation | Meal-policy implementation |
| D-06 | Local scheduled times, missed-run catch-up, date-only migration semantics | Store instants consistently; determine due business occurrences in Europe/Skopje | Scheduling design |
| D-07 | Idempotency retention, raw-source retention, sensitive audit retention/export/deletion | Minimize raw payloads; retain stable provenance and replay protection | Ingestion and schema design |
| D-08 | Owner login, MFA, recovery and registration lock | Provision one owner; deny public enrollment; prefer strong MFA and tested recovery | Identity selection |
| D-09 | Intended ChatGPT plan, workspace, client (web/mobile/desktop), plugin installation permissions | Test the exact surface; do not infer eligibility from this Codex session | MCP feasibility sign-off |
| D-10 | Supabase OAuth beta acceptance, resource/audience support, registration path and fine-grained grants | Evaluate Supabase first; enforce Montra grants independent of OIDC scopes | Final identity choice |
| D-11 | Hosting region/budget, uptime, recovery point/restore-time targets and off-site export | Managed PostgreSQL; bounded jobs; buy only needed services after comparison | Provisioning / production |
| D-12 | Minimum first-release feature membership | Keep MCP and reliable non-cash automation required; agree essential meal/debt/budget scope explicitly | Release commitments |
| D-13 | Sheets access/export, sample history, totals and cutover approach | Owner-reviewed private sample and read-only inventory first; freeze or reconcile writes at cutover | Migration mapping |
| D-14 | Current Shortcut logic, iOS version/device, supported cards, issuer/country and bank/Payoneer API rights | Capture synthetic/redacted samples and test each source; reject unsupported automation claims | Adapter selection |
| D-15 | Notification channels and sensitive content allowed | In-app operational status first; select push/email/chat delivery with explicit permission | Alerts and reports |
| D-16 | Database access, domain command placement, pooling, ORM and migration owner | Central command boundary with restricted write paths; select one migration authority | Schema implementation |
| D-17 | Licensing, security contact, reviewer availability and GitHub policy | Retain template process; configure enforceable rules matching actual collaborators | External contribution / merge policy |

## Proposed architectural boundaries

The approved ledger direction does not yet select table layouts, precision limits, an ORM, SQL-versus-TypeScript command placement, auth claims, or an execution host. Financial invariants must hold for every entry point, including privileged jobs and direct database APIs. RLS alone cannot enforce balanced multi-entry financial operations.

Compare two command placements during later design:

- A server command service using a restricted transactional database role. It must not trust caller-supplied owner IDs; privileged connections do not automatically apply end-user RLS.
- Narrow database command functions invoked with user context. They can enforce atomicity but require explicit grants and careful privilege/security-definer review.

Either option must deny unrestricted ledger mutation through the Data API. Direct read access, if chosen, requires explicit grants and tested owner policies. Supabase publishable keys are not authorization; service-role/secret keys stay server-side and must not become general shortcuts around policy.

## Selection gates

1. **Product contract:** approve D-01 through D-07 sufficiently to write behavioral tests.
2. **Supabase identity:** demonstrate discovery, PKCE, intended registration route, exact resource/audience validation, grant enforcement and revocation behavior with the actual ChatGPT client.
3. **Jobs:** show a durable job survives consumer failure, retry produces one financial effect, overdue work catches up once, and poison work becomes visible.
4. **Operations:** accept measured runtime limits, costs and recovery policy; test restore separately from normal backups.
5. **Migration:** reconcile an owner-approved sample without altering the source or losing history.

Execution of these gates may require a sandbox, dependency installation, device work, or cloud resources. Phase 0 currently authorizes research and plans only; those execution tasks remain proposed issues for later approval. No schema is finalized in this bundle.
