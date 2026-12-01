# Integration feasibility

Research date: 2026-12-01. Status: documentation-based investigation only. No device, Shortcut, ChatGPT account, Supabase project, bank account, private Sheet, or production endpoint was accessed or tested. Proposed tests are not completed tests.

## Apple Pay through iPhone Shortcuts

**Finding: plausible supported trigger; reliability and coverage unproven for the owner's setup.** Apple's [transaction trigger documentation](https://support.apple.com/en-ie/guide/shortcuts/apd65c67538a/ios) describes Wallet transactions and a selected-card tap trigger. The search-indexed official passage supports that limited claim; full-page retrieval was rate-limited in the research browser and an alternate fetch did not yield the relevant body. Do not treat it as proof of a complete transaction-feed API.

Apple Pay merchant payment APIs are not a general personal banking-history source. Montra's proposed path is an automation on the owner's device posting a structured event to an authenticated Montra ingestion endpoint. Amount, currency, merchant, timestamp, card identifier and native event ID are candidate inputs to inspect, not fields assumed present or authoritative.

| Test group | Evidence required before calling the integration reliable |
| --- | --- |
| Device/issuer coverage | Record iOS/device/card/issuer/country; test every intended card and relevant phone/watch context |
| Payload | Redacted observed fields, decimal/currency formats, time semantics and account mapping; identify unavailable fields |
| Trigger semantics | Establish what purchases fire, whether approval/unlock is needed, and behavior for refunds, declined taps, online payments and physical-card use |
| Delivery failure | Network timeout, server error, lock/background state, lost response, retry and re-fired automation |
| Identity/duplicates | Stable delivery key across retries; conflict handling; distinguish repeated trigger from repeated HTTP request |
| Reconciliation | Compare captured events with a statement/export; record omissions, pending-versus-posted differences and overlapping sources |

No coverage percentage or unattended-delivery guarantee is claimed. Run a consented synthetic/small-value test plan later; preserve redacted evidence, not payment credentials. Configure a narrowly scoped, revocable device credential rather than a Supabase secret/service-role key. Validate mapped source accounts server-side. Limit payload size and rate; prevent replay and expose failures. If a device temporarily buffers an event, it is an unconfirmed delivery proposal, not an offline financial posting; reliable buffering itself remains unproven.

Duplicate-safe delivery is feasible even if a response is lost, provided the request key survives retries. It cannot repair events the device never emits. If currency/source identity cannot be resolved safely, quarantine the event for owner correction rather than guess. A read-only statement import can provide reconciliation/fallback; report coverage limitations explicitly.

## Cash and existing Shortcuts

Cash entry stays manual. The owner may manually invoke an iPhone Shortcut instead of typing into the web app. Later inspect its current inputs, account mapping, Google Sheets write behavior, error handling and authentication. Do not assume it already provides stable IDs. At cutover, avoid writing the same event independently into both systems without an agreed mapping/reconciliation strategy. The existing Shortcut and real Sheets were not inspected in Phase 0.

## ChatGPT through Montra MCP

**Finding: documented protocol and authentication routes exist; exact account/client compatibility remains open.** OpenAI's [plugin quickstart](https://developers.openai.com/plugins/quickstart) describes a personal MCP-backed plugin in ChatGPT Work on the web. Its [custom-server help article](https://help.openai.com/en/articles/12584461-connecting-custom-mcp-servers-in-chatgpt) describes Business/Enterprise/Edu workspace availability. These describe different surfaces/rollouts; neither establishes what this owner's intended account supports. Do not repeat the earlier broad inference that only business plans can use every custom MCP route. Verify the exact intended surface and permission before committing a release dependency.

Montra requires its own domain MCP server, exposing balances, history and validated commands. Supabase's [administrative MCP](https://supabase.com/docs/guides/ai-tools/mcp) is a developer tool with database/admin capabilities, not Montra's end-user interface. It must not be substituted for validated financial tools or connected to production as the conversational product.

Proposed initial tools (names/contracts still draft):

| Read tools | Write tools |
| --- | --- |
| `get_balances`, `list_transactions`, `get_monthly_report` | `record_income`, `record_expense`, `record_transfer` |
| `list_expected_income`, `list_debts` | `confirm_expected_income`, `record_loan`, `record_repayment` |

Tools must accept structured amounts/currencies, account references and durable request identities; return stable operation IDs and explicit financial state; and use the same financial command boundary as the web. No arbitrary SQL, table updates, balance-setting tool, or embedded chatbot. A simple MCP connection does not require a custom chat UI or an OpenAI API model subscription in Montra.

### Authentication and permission proof plan

Use [OpenAI's current OAuth requirements](https://developers.openai.com/plugins/build/auth) as the compatibility contract. Supabase's [MCP auth guide](https://supabase.com/docs/guides/auth/oauth-server/mcp-authentication) supplies a candidate path, not proof it meets every target-client behavior. Registration may use supported DCR/pre-registration; do not assume Supabase supports CIMD merely because OpenAI does.

1. Inspect actual authorization metadata and test protected-resource discovery/challenge, redirect URI and PKCE S256 exchange.
2. Verify the intended registration method and persistent client identity; deny unapproved users/clients even if dynamic registration is enabled.
3. Demonstrate `resource` binding and a token audience restricted to Montra MCP, including refresh. Default audience and manual JWT-hook examples alone are insufficient proof.
4. Implement later a consented server-side Montra capability grant; standard identity scopes must not be mistaken for financial read/write scopes. A read-only client must fail writes through every route, including direct APIs.
5. Test invalid signature, wrong issuer/audience, expiry, revoked grant/session, refresh, reconnect and denied consent. Define immediate revocation versus token-expiry behavior.
6. Test a synthetic read, one permitted financial command, malformed input, duplicate delivery and ambiguous account selection in actual ChatGPT. Never let the model guess a financial account or amount.

ChatGPT confirmation UX varies by host and policy. Montra must enforce its own write permissions regardless of whether the host presents a confirmation dialog. Proposed policy: consented routine writes may post after validation; destructive/bulk/correction operations require a server-enforced review/confirmation mechanism. Exact boundary is open, avoiding unnecessary friction for normal automation.

If Supabase cannot meet the resource/permission contract without unsafe token acceptance, compare a compatible established authorization provider such as Auth0 and document the extra operational cost. Do not build an ad hoc OAuth server to bypass the failure. Prefer initial MCP hosting alongside the application unless measurements justify another host; Edge transport/session/runtime compatibility remains untested.

## Other automation sources

Bank/Payoneer ingestion and meal-card feeds remain **not evaluated for account-specific access**. Record provider, country, available API/export, authorization, rate limits, history window, stable IDs, pending/posted/refund coverage and terms before selecting any adapter. Do not assume open-banking coverage or scrape credentials. Scheduled reference FX is technically plausible, but choose and verify MKD coverage, historical data, licensing and failure policy first.

## Feasibility conclusion

Proceed with requirements and a Supabase-first comparison. Early execution gates are essential before provider selection and before declaring automation/MCP complete. Phase 0 delivers this evidence and test design only. Device tests, hosted prototypes, account connections, API keys, dependency installation and application code require further approval. MCP delivery remains the phase immediately after the usable core; these gates do not demote it or automation to optional enhancements.
