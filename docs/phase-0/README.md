# Montra — Phase 0 planning documents

Prepared 2026-12-01. Status: **draft for owner review**.

These documents record the approved product direction and proposes the remaining requirements, architecture decisions, roadmap, and GitHub issues. It contains no application implementation, dependency installation, migrations, finalized schema, or deployed infrastructure. Issue drafts remain files for review; live issues, labels and repository settings have not been created or changed.

Repository baseline: [mahmutmft/montra, master at 6160073a46c9e0cdba79c9f5f10d10f4e514a8e8](https://github.com/mahmutmft/montra/tree/6160073a46c9e0cdba79c9f5f10d10f4e514a8e8). The current branch was rechecked on the preparation date. These documents are submitted on a documentation branch for review; product proposals and provider selection remain unapproved unless explicitly identified as owner decisions.

## Read in this order

Start with the concise [review summary](REVIEW_SUMMARY.md), then use the detailed documents below as needed.

1. [Product requirements](PRODUCT_REQUIREMENTS.md): approved constraints, functional requirements, and release expectations.
2. [Financial rules](FINANCIAL_RULES.md): invariants and concrete acceptance scenarios, without a schema.
3. [Open decisions](OPEN_DECISIONS.md): unresolved questions, proposed defaults, and selection gates.
4. [Stack evaluation](STACK_EVALUATION.md): Supabase compared with separate database, identity, and worker providers.
5. [Integration feasibility](INTEGRATION_FEASIBILITY.md): Apple Pay, ChatGPT MCP, cash Shortcuts, and other sources.
6. [Roadmap](ROADMAP.md): MCP immediately after the usable financial core; automation is required throughout.
7. [Proposed GitHub backlog](BACKLOG.md): ordered issue index and complete individual issue drafts.
8. [Engineering-template review](TEMPLATE_REVIEW.md): verified gaps and proposed configuration changes.
9. [Project-context replacement](../PROJECT_CONTEXT.md): project planning context, including decisions still open.
10. [Sources and verification](SOURCES.md): dated evidence, confidence, and limits.

## Decision summary

Approved by the owner: personal single-user product; MKD reporting with EUR/USD; Europe/Skopje; automation as a core requirement; manual cash capture; ChatGPT as the primary conversational interface through MCP; no embedded chatbot; preserved Sheets history; restricted meal funds excluded from unrestricted funds; no offline financial writes in V1; ledger integrity, exact arithmetic, atomic transfers, idempotency, auditability, and forecasts separate from balances.

Recommended for evaluation, **not selected**: TypeScript/Next.js with hosted Supabase PostgreSQL, Auth, Cron, and Queues; a Montra-specific MCP endpoint; bounded background consumers. Auth0 and Graphile Worker remain alternatives rather than committed infrastructure. Supabase OAuth beta status, absence of custom OAuth scopes, resource/audience compatibility, and runtime limits require explicit acceptance and later execution tests.

## Review requested

- Accept or revise the proposed financial definitions, especially available balance, pending transactions, loan treatment, FX policy, and meal-card rules.
- Confirm login/recovery preferences, ChatGPT account/client surface, hosting budget/location, and acceptable data-loss/recovery windows.
- Review the stack recommendation and its proof requirements. Approval of these documents does not mean compatibility tests have passed.
- Select which draft issues may be published. `DRAFT-xx` identifiers are local planning references, not GitHub issue numbers.

The owner authorized publishing these documents directly as a documentation PR while keeping issue creation pending review. No issue number is fabricated. After review, publish only the approved backlog subset and use real issue-linked branches for implementation. Application work and dependency installation require separate authorization.
