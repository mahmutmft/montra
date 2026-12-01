# Phase 0 — review summary

Prepared 2026-12-01. Documentation/research complete for review; no application implementation, dependency installation, schema finalization, cloud provisioning or live issue/settings changes were performed. The owner authorized publishing these documents through a documentation branch and PR.

## What is settled

Your approved direction is recorded throughout: personal single-user scope; MKD reporting with EUR/USD; Europe/Skopje; required automation with manual cash capture; ChatGPT as the primary conversational interface through MCP; no embedded chatbot; preserved Sheets history; restricted meal funds separated; no offline financial writes in V1; exact, atomic, idempotent and auditable ledger operations; expected income separate from actual funds.

## What the research recommends

**Supabase is the leading consolidation candidate, not a selected provider.** Compare its PostgreSQL/Auth/Cron/Queues option against Supabase plus Graphile Worker and separate PostgreSQL/Auth0/Graphile infrastructure. Add services only when evidence justifies them. The main open gate is a secure, working ChatGPT OAuth connection: Supabase's OAuth server is currently beta, custom financial OAuth scopes are unavailable, and exact resource/audience handling requires proof. Propose independent server-enforced Montra capability grants; do not relax token validation to achieve compatibility.

Cron, Queues and consumers solve different parts of automation. Durable work still needs idempotent effects, retry/dead-letter handling, catch-up and visibility. Bounded Edge execution may fit short jobs; long/CPU-heavy work needs measurement, chunking or an explicitly selected alternative.

Apple documents a Wallet tap trigger. Device/card payload, coverage and unattended reliability remain unverified. The integration document defines the evidence matrix rather than promising complete banking capture. OpenAI documents custom MCP routes, but actual account/client eligibility and interoperability have not been tested.

## Review points

1. **Financial definitions:** available/pending balances, FX valuation/rounding, refund policy, loan principal, receipt matching and retention. See [financial rules](FINANCIAL_RULES.md).
2. **Owner input:** login/MFA/recovery preferences, exact ChatGPT surface, meal-card policy, private Sheets sample/current Shortcut, hosting budget/location and recovery targets. See [open decisions](OPEN_DECISIONS.md).
3. **Stack acceptance:** accept or revise Supabase-first evaluation, its beta risk and the required OAuth/jobs proof gates. See [comparison](STACK_EVALUATION.md) and [integration evidence](INTEGRATION_FEASIBILITY.md).
4. **Roadmap:** approve MCP immediately after usable core, then broad migration/automation and later domain expansion. Automation remains a required product outcome. See [roadmap](ROADMAP.md).
5. **Backlog/publication:** select from [26 proposed issues](BACKLOG.md). No issue number/assignee/deadline has been invented. DRAFT-01 is the documentation-adoption entry point; future executable spikes and implementation require separate approval.
6. **Template changes:** default-branch guide mismatch, absent documented labels, unprotected branch, placeholder context, real CI/deploy requirements, security contact and license. See [template review](TEMPLATE_REVIEW.md).

## Verification and limits

Checked the documents' internal links, required issue sections, label vocabulary, dependency references and absence of dependency cycles. There is no application test suite to run. Vendor capabilities are documentation findings; no live integration, import, restore, device, or hosted prototype test has been performed. No final tables, DDL or migrations are included.

These documents are submitted for review in the repository. After review, publish only approved backlog issues. GitHub configuration, sandbox execution and later implementation remain explicit subsequent approvals. Full detail and source evidence are linked from the [document index](README.md).
