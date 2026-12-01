# Sources, evidence and verification limits

Research date: 2026-12-01 (Europe/Skopje). Sources can change; recheck before implementation. Only official provider documentation and repository evidence support service claims. Recommendations and proposed acceptance scenarios are Montra design work, not vendor guarantees.

## Repository evidence

| Source | Evidence used |
| --- | --- |
| [Repository tree at reviewed SHA](https://github.com/mahmutmft/montra/tree/6160073a46c9e0cdba79c9f5f10d10f4e514a8e8) | Complete engineering-template file inventory; no app/manifests/schema |
| [AGENTS](https://github.com/mahmutmft/montra/blob/6160073a46c9e0cdba79c9f5f10d10f4e514a8e8/AGENTS.md), [contribution guide](https://github.com/mahmutmft/montra/blob/6160073a46c9e0cdba79c9f5f10d10f4e514a8e8/CONTRIBUTING.md) | Issue/branch/PR/review/validation conventions and labels |
| [Project context](https://github.com/mahmutmft/montra/blob/6160073a46c9e0cdba79c9f5f10d10f4e514a8e8/docs/PROJECT_CONTEXT.md), [setup checklist](https://github.com/mahmutmft/montra/blob/6160073a46c9e0cdba79c9f5f10d10f4e514a8e8/docs/SETUP_CHECKLIST.md) | Placeholders and setup expectations |
| [Workflow sources](https://github.com/mahmutmft/montra/tree/6160073a46c9e0cdba79c9f5f10d10f4e514a8e8/.github/workflows) | Actual CI coverage, read permissions and mutable scanner images |
| [Branch API](https://api.github.com/repos/mahmutmft/montra/branches), [rulesets](https://api.github.com/repos/mahmutmft/montra/rulesets) | `master` at reviewed SHA, unprotected; empty repository rulesets; rechecked during this drafting turn |
| [Actions history](https://github.com/mahmutmft/montra/actions), [successful CI run](https://github.com/mahmutmft/montra/actions/runs/46542775759) | Five successful checks on the reviewed commit in the initial repository review; no local rerun |
| [Labels API](https://api.github.com/repos/mahmutmft/montra/labels?per_page=100) | Default labels only; fetched read-only because connector URL allowlist omitted this endpoint |
| [Issues](https://github.com/mahmutmft/montra/issues), [PRs](https://github.com/mahmutmft/montra/pulls) | Connected searches returned no issues/PRs, rechecked before drafting backlog |

No GitHub Projects board, collaborator list, private security reporting setting, installed review integration or account billing plan was verified. Do not mark those setup tasks complete from this research.

## Provider sources

| Source | Finding / limitation |
| --- | --- |
| [Supabase changelog](https://supabase.com/changelog.md) | Scanned for relevant Auth, SDK, CLI, Cron and API changes; exact versions remain unselected |
| [Node support change](https://supabase.com/changelog/45715-deprecation-notice-dropping-support-for-node-js-20) | Old Node 20 examples are not a current SDK baseline |
| [Cron API change](https://supabase.com/changelog/19298-directly-updating-rows-in-the-cron-job-table-is-no-longer-allowed) | Use documented scheduling interfaces, not direct extension-table writes |
| [OAuth setup](https://supabase.com/docs/guides/auth/oauth-server/getting-started) | OAuth server is beta; consent UI and configuration required |
| [OAuth flows](https://supabase.com/docs/guides/auth/oauth-server/oauth-flows) | PKCE/refresh support; standard identity scopes; custom scopes currently unavailable |
| [OAuth token security](https://supabase.com/docs/guides/auth/oauth-server/token-security) | Client-specific policy/custom claims possible; identity scopes alone do not restrict financial data |
| [Supabase MCP authentication](https://supabase.com/docs/guides/auth/oauth-server/mcp-authentication) | Candidate auth integration for a custom application MCP server |
| [Supabase administrative MCP](https://supabase.com/docs/guides/ai-tools/mcp) | Developer/admin server is distinct from Montra's domain tools |
| [Cron](https://supabase.com/docs/guides/cron), [scheduled functions](https://supabase.com/docs/guides/functions/schedule-functions) | Scheduled SQL/HTTP; scheduling is separate from durable consumer execution |
| [Queues](https://supabase.com/docs/guides/queues), [PGMQ](https://supabase.com/docs/guides/queues/pgmq), [Edge consumers](https://supabase.com/docs/guides/queues/consuming-messages-with-edge-functions) | Queue storage/visibility and explicit consumer handling; business effects still require idempotency |
| [Edge limits](https://supabase.com/docs/guides/functions/limits) | Bounded runtime, CPU, memory and request timeout; no persistent-worker assumption |
| [Backups](https://supabase.com/docs/guides/platform/backups) | Daily/PITR distinctions; storage-object recovery separate |
| [Graphile Worker](https://worker.graphile.org/docs) | Alternative persistent Node execution, PostgreSQL queue, retry/backoff |
| [OpenAI authentication](https://developers.openai.com/plugins/build/auth) | MCP OAuth discovery, registration, PKCE, resource/audience and verification contract; Auth0 alternative |
| [OpenAI personal-plugin quickstart](https://developers.openai.com/plugins/quickstart) | Personal MCP plugin path for ChatGPT Work web |
| [OpenAI custom-server help](https://help.openai.com/en/articles/12584461-connecting-custom-mcp-servers-in-chatgpt) | Workspace/plan-oriented guidance; exact owner eligibility still unverified |
| [Apple transaction triggers](https://support.apple.com/en-ie/guide/shortcuts/apd65c67538a/ios) | Official indexed selected-card tap trigger; full research-browser retrieval hit rate limits; field/coverage reliability untested |

Supabase documentation was searched with its read-only documentation tool and relevant Markdown pages retrieved directly. The research did not query any user's Supabase projects or execute SQL. OpenAI documentation was fetched as official Markdown for precise current requirements. Apple evidence supports the existence of the trigger only.

## Verification performed on the deliverable

The review bundle is checked for file existence, internal Markdown links, expected issue sections, unique draft/requirement references, valid issue dependencies and acyclic ordering. No application build/lint/test command exists or was run. No dependencies were installed. No live integration, backup restore, import or payment/device test was performed. There is no SQL/DDL, migration, lockfile, package manifest or application code in the delivered bundle.

Research evidence establishes that candidate capabilities are documented; it does not establish interoperability, reliability, cost, production security, or suitability for the owner's device/account. Those remain the explicitly proposed execution gates.
