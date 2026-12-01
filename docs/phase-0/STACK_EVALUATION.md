# Technology stack evaluation

Status: recommendation for review, **not a final infrastructure decision**. Research date: 2026-12-01. Documentation was checked; no project, OAuth client, worker, or database was provisioned or tested.

## Recommendation

Evaluate **hosted Supabase PostgreSQL + Auth + Cron + Queues** as the leading consolidation option. Keep the application as a TypeScript modular monolith with a thin Montra MCP adapter and a shared financial command boundary. Add an external worker or identity provider only when a documented limitation justifies it. Supabase does not itself host the Next.js application or supply Montra's financial MCP tools.

This recommendation is conditional on OAuth compatibility, fine-grained grants, job recovery, cost, backup, and regional requirements. Database schema, deployment provider, ORM, exact versions, and command placement remain open.

## Compare complete options

| Criterion | A: Supabase DB/Auth/Cron/Queues + bounded consumers | B: Supabase DB/Auth + Graphile Worker | C: Managed PostgreSQL + Auth0 + Graphile Worker |
| --- | --- | --- | --- |
| Operational footprint | One backend platform plus app/MCP host; Edge consumers possible | Same platform plus persistent Node worker | Database, identity provider, web host and worker to operate/integrate |
| Financial atomicity | PostgreSQL transactions/constraints; command design still required | Same | Same |
| Identity | Integrated owner Auth; OAuth server beta and grant restrictions need acceptance | Same identity constraints as A | Separate identity integration; supported MCP patterns documented by OpenAI |
| Scheduling | Cron can run SQL or invoke HTTP; Queues hold work | Graphile cron/retry machinery; coordinate with any remaining Supabase schedules | Graphile scheduler/retry machinery |
| Execution | Short SQL/Edge/app consumers; limits matter | Persistent Node process handles longer or CPU-heavy jobs | Persistent Node process handles longer or CPU-heavy jobs |
| Retry ownership | Montra defines visibility windows, backoff, max attempts, dead-letter/archive, catch-up and monitoring | Worker supplies retry/backoff; handlers still idempotent and failures monitored | Same worker behavior; extra vendor boundaries |
| Portability | PostgreSQL portable; Auth, queue API and Edge adapters require replacement on exit | Node jobs portable; Auth remains coupled | Identity/worker/database independently replaceable, with more integration effort |
| Cost drivers | Backend plan, compute, backups/PITR, invocations/egress, app host, email and off-site backup | A plus worker host; may reduce Edge usage | DB and backup plan, identity plan, app and worker hosting, email/egress |
| Best fit | Small personal system with bounded work and accepted OAuth solution | Supabase identity works but runtime/consumer complexity merits a worker | Supabase identity fails mandatory MCP/security needs or beta policy is unacceptable |

No spend or plan has been approved. Compare a baseline month including staging, uptime, backup retention, outbound email, off-site export and expected invocation volume before selecting. Free-tier availability is not an acceptable substitute for a recovery plan. Consult current [Supabase pricing](https://supabase.com/pricing), [Auth0 pricing](https://auth0.com/pricing), and actual host estimates rather than assuming any option costs zero.

## Supabase capability assessment

**PostgreSQL:** suitable for exact amounts, atomic ledger posting, constraints, provenance and reconciliation. Managed hosting does not design or validate the ledger. Decide pooler/direct connection use and transaction behavior before choosing an ORM. Database read exposure, private schemas and command grants are design decisions, not assumed defaults.

**Owner authentication and MCP authorization:** Supabase Auth can authenticate the owner. Its [OAuth server](https://supabase.com/docs/guides/auth/oauth-server/getting-started) is currently documented as beta, supports PKCE, and requires an application consent route. [OAuth flows](https://supabase.com/docs/guides/auth/oauth-server/oauth-flows) currently support standard identity scopes, not custom application scopes. Consequently, strings such as `transactions:write` cannot simply be declared as working Supabase OAuth scopes.

Propose server-enforced Montra grants keyed to authenticated owner and approved OAuth client: read-only versus specific write capabilities, revocable independently. [Token-security documentation](https://supabase.com/docs/guides/auth/oauth-server/token-security) explains client-specific RLS and custom claims/audiences. Those facilities do not prove complete compatibility with OpenAI resource indicators. Explicitly test `resource` handling, audience binding, user/client identity, token refresh and revocation. Never accept the generic `authenticated` audience as sufficient MCP resource isolation merely to make a test pass. Direct Data API access must not bypass the MCP client's grants or financial command boundary.

Use asymmetrically signed tokens, verified issuer/audience/expiry, explicit owner checks, and current grant checks. Do not use user-editable `user_metadata` as permission authority. Revoking refresh tokens or signing out is not proof that a previously issued JWT is immediately unusable; sensitive operations require current authorization/session checks or a documented accepted expiry window. Final mechanism is D-08/D-10.

**Scheduling and queues:** [Cron](https://supabase.com/docs/guides/cron) schedules SQL/functions/HTTP and recommends at most eight concurrent jobs, each no longer than ten minutes. This is distinct from [Queues](https://supabase.com/docs/guides/queues), which persist messages. A consumer must process and acknowledge them. A queue visibility window does not guarantee exactly one financial effect after a crash. Use idempotent commands and explicit retry/dead-letter policy.

[Edge Functions limits](https://supabase.com/docs/guides/functions/limits) currently include 256 MB memory, 2 seconds CPU per worker, 150 seconds free/400 seconds paid wall time, and a separate 150-second request idle timeout. Short I/O-heavy consumers may fit; long imports and report rendering need chunking or another host. Returning an HTTP response is not evidence durable background work completed. Cron/Edge invocation alone must not be treated as a durable workflow engine.

Proposed job flow: determine due business occurrences in Europe/Skopje; enqueue durable work transactionally where feasible; consume bounded batches; invoke validated financial commands; acknowledge only after durable completion; retry safely; surface exhausted jobs and missed occurrences. If a job fails after commit but before acknowledgement, replay must recover the prior operation. Do not install a second queue automatically.

**Backups:** [Supabase backup documentation](https://supabase.com/docs/guides/platform/backups) distinguishes paid daily backups and optional PITR. Database backups exclude stored object contents and do not replace app/configuration recovery. Select an RPO/RTO, independent exports, retention and restore drill before production data is authoritative.

## Other stack choices

| Layer | Current recommendation | Commitment / remaining evaluation |
| --- | --- | --- |
| Web/runtime | TypeScript, supported Node LTS, Next.js, pnpm | Proposed; pin compatible versions only after approval |
| UI | Tailwind and shadcn/ui; accessible responsive components | Proposed; verify focus, contrast and screen-reader behavior |
| Database access | Compare Supabase client/RPC against Drizzle transactions and restricted direct connections | Unselected; one migration authority and one financial command boundary |
| Validation | Zod at external boundaries | Proposed; validation is not authorization or accounting integrity |
| MCP | Official MCP SDK; short request handlers invoking application services | Proposed; choose host after transport/OAuth testing |
| Jobs | Supabase Cron/Queues first; Graphile only if evidence warrants | Unselected; avoid duplicated schedulers |
| Tests | Vitest, real PostgreSQL integration tests, Playwright; pgTAP if substantial database functions | Proposed; no test tooling installed |
| AI | Optional suggestions via existing ChatGPT/MCP or a separately approved classifier | No embedded bot and no assumed extra model subscription/service |

[Graphile Worker](https://worker.graphile.org/docs) provides PostgreSQL-backed execution and retries with at-least-once semantics. It is a credible alternative when persistent Node execution is necessary, not a prerequisite for automation. [OpenAI's identity guidance](https://developers.openai.com/plugins/build/auth) documents Auth0 as an option; this does not justify selecting a second identity provider before the Supabase gate.

## Changelog implications and gates

The [Supabase changelog](https://supabase.com/changelog.md) was scanned for relevant changes. Current setup work must verify CLI configuration conventions, SDK compatibility and framework guidance rather than copy old snippets. Node 20 support has been dropped from Supabase JS libraries; use a supported Node LTS meeting current SDK requirements. TypeScript 5+ support is the forward target. New CLI projects may use `config.jsonc`; do not assume every project uses `config.toml`. Cron jobs must be managed via supported scheduling APIs, not direct writes to extension internals.

Before final selection, the proposed spikes must produce actual results for OAuth/client compatibility, permissions/revocation, queue crash/retry/catch-up, bounded execution, and an operating-cost/recovery comparison. Until then, option A is preferred for evaluation, with B/C held as explicit fallbacks. See D-08 through D-11 and D-16 in [open decisions](OPEN_DECISIONS.md).
