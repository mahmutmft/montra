# Montra — project context

Status: Phase 0 planning context for review; prepared 2026-12-01. Application implementation is not authorized by this document.

## Product goal

Montra is a personal, single-user financial management application: **Your money, on autopilot.** Automate non-cash capture wherever reliable, authorized integrations exist; cash is entered manually through the web app or an existing iPhone Shortcut. ChatGPT is the primary conversational interface through Montra MCP tools. There is no embedded chatbot.

Primary reporting currency: MKD. Supported initial currencies: MKD, EUR, USD. Business calendar and reporting timezone: Europe/Skopje. Restricted student meal funds remain separate from unrestricted available balances. Expected income is a forecast until receipt is confirmed. Existing Sheets history must eventually migrate with balances and provenance preserved.

## Stack and versions

No application stack, package versions, dependencies, or cloud projects have been finalized or installed. The leading option is TypeScript/Next.js and hosted Supabase PostgreSQL, Auth, Cron, and Queues, subject to the [stack evaluation](phase-0/STACK_EVALUATION.md). Auth0, Graphile Worker, Drizzle, hosting, and migration tooling remain choices to evaluate, not requirements.

## Architecture and important directories

Approved direction: modular monolith; one validated financial command boundary shared by web, Shortcuts, jobs, and MCP. Ledger-backed balances, exact amounts, atomic posting, idempotency, and audit trails are mandatory. No final schema is defined.

- `docs/phase-0/`: requirements, financial rules, decisions, research, roadmap, and proposed backlog.
- `.github/`: existing workflow, issue, PR, and ownership conventions.
- Proposed later: `src/modules/` for financial domains; `src/integrations/` for source adapters and MCP; `src/jobs/` for consumers; `tests/` for domain, PostgreSQL, and user-flow checks.
- Select one migration history owner after stack approval; do not maintain competing Drizzle and Supabase migration histories.

## Setup commands

There are no application setup commands yet. Do not install dependencies or provision resources during Phase 0. Repository default branch is `master`; the contribution guide's `main` reference needs correction if `master` is retained.

## Validation commands

- Build: unavailable; no application or build configuration exists.
- Lint/type check: unavailable; no application tooling exists.
- Tests: unavailable; no application test suite exists.
- Existing Actions: required-file check, repository hygiene, Gitleaks, Semgrep, and GitHub Actions Dependabot updates. Their success is not application validation.

Later implementation PRs must document actual commands and results here. Missing, skipped, or unconfigured checks do not count as successful validation.

## Security considerations

Authenticate the owner and authorize every request, including MCP and jobs. Single-user scope is not anonymous access. Keep provider administration tools separate from Montra's financial tools. Do not expose secret/service-role keys or unrestricted ledger writes. Use least-privilege database access and RLS where data is exposed. Financial commands must validate ownership, amounts, currencies, grants, idempotency, and audit attribution. No production data in public issues, fixtures, or CI logs. Backups, independent export, and tested restoration are required before relying on Montra as the authoritative record.

## Non-goals / constraints

No embedded chatbot; no offline financial writes in V1; no assumed bank/payment-provider coverage; no payment execution or money movement through external banking rails in the initial product. Internal account-transfer recording does not itself move money. No multi-user sharing or public registration in the initial product. No application implementation, dependency installation, or finalized schema during Phase 0.

Scope and release membership still require approval as recorded in [open decisions](phase-0/OPEN_DECISIONS.md).
