# Product requirements

Status: Phase 0 review draft, 2026-12-01. `Approved` denotes explicit owner decisions; `Proposed` denotes details awaiting review. Requirement IDs are planning references.

## Approved product constraints

| ID | Requirement |
| --- | --- |
| P-01 | Personal, single-user product initially; protect the owner's data and deny other identities. |
| P-02 | Report primarily in MKD; maintain account amounts in MKD, EUR, or USD. |
| P-03 | Use Europe/Skopje for reporting periods and business-calendar rules. |
| P-04 | Automation is a core requirement. Automate non-cash activity wherever reliable, authorized integrations are available; record cash manually. |
| P-05 | ChatGPT is the primary conversational interface through MCP. Do not embed a chatbot. |
| P-06 | Preserve Google Sheets financial history during eventual migration. |
| P-07 | Keep restricted meal funds outside unrestricted available balances. |
| P-08 | V1 excludes offline financial writes. |
| P-09 | Ledger-backed balances, exact arithmetic, atomic transfers, idempotency, auditability, and separate expected income are mandatory. |
| P-10 | Deliver MCP immediately after the usable financial core. |

## Functional requirements

| ID | Capability and proposed acceptance boundary |
| --- | --- |
| R-01 | Dashboard: native-currency balances, explicitly converted MKD total, monthly income/expenses, category spending, expected income, and charts. Restricted, expected, and pending amounts have distinct labels. |
| R-02 | Accounts: cash, bank accounts, Payoneer, and restricted meal accounts; per-account history. Cards are payment instruments linked to funding accounts unless independently funded. |
| R-03 | Transactions: record income, expenses, linked transfers, source and category; history filtering and auditable correction. No transfer inflation of income/expenses. |
| R-04 | Ingestion: authenticated source adapters, stable event identity where available, validation, duplicate candidate review, and reconciliation against authoritative records. |
| R-05 | Automation operations: persistent jobs, retry policy, backlog/failure visibility, recoverable failures, source last-success indicators, scheduled FX refresh and reports. Missing automation must be visible. |
| R-06 | Expected income: planned date/amount, pending and partial receipt states, linked actual receipts, cancellation, and no duplicate income on repeated confirmation. |
| R-07 | Debts/loans: lent/borrowed principal, linked partial/full repayments, outstanding amounts and history; proposed reporting separates principal from income/expenses. |
| R-08 | Meal funds: policy-driven allowances, eligible spending, expiry, working days and holidays; exact rules require authoritative input before implementation. |
| R-09 | Budgets/subscriptions: monthly/category limits, recurring obligations, upcoming payments and alerts; schedules alone do not prove payment. |
| R-10 | MCP: balances/history/reports plus validated transaction, debt and expected-income commands. Results include stable operation IDs and clear posted/pending/rejected outcomes. |
| R-11 | Migration: dry-run validation, source mapping, provenance, reconciliation per account/currency, duplicate-safe re-run, recoverable cutover and retained source export. |
| R-12 | Interface: responsive/mobile-first, light/dark themes, keyboard and screen-reader usability, installable PWA, clear connection/error state. |

## Quality requirements

- A successful financial command commits a valid financial result and audit attribution atomically. A failure must not leave half a transfer or an unexplained balance change.
- Deterministic calculations use explicit precision, rounding, timezone, and historical rate policies. A report identifies its period and rate assumptions.
- The owner can inspect automation health, resolve exceptions, correct errors, export records, and recover access.
- AI-assisted interpretation may suggest categories or prepare a command. It cannot bypass the same validation used by the web interface.
- Inputs from merchants, Sheets, and tool results are untrusted data. They must not grant permissions or become instructions for other tools.
- Backups and restoration are exercised before production cutover. Recovery point/restore-time targets and performance budgets remain open rather than invented.

## V1 boundary proposed for review

V1 must provide a trustworthy financial core, useful dashboard, working ChatGPT connection, manual cash entry, at least one verified non-cash automation path, automation health/recovery, reconciled historical migration, and correct separation of restricted funds. The exact inclusion of complete meal-policy automation, advanced budgets, reports, and debt features is D-12; no approved product requirement is removed by sequencing it later.

If no reliable non-cash provider route is found, record this as a release-blocking scope decision; do not quietly relabel a fully manual tracker as the agreed product. Manual corrections and import fallbacks remain necessary even when automation is working.

Initial non-goals proposed: public registration, household sharing, investment/tax accounting, initiating bank payments, and autonomous external financial decisions. Recording a transfer is bookkeeping, not execution of a payment.

## Critical user journeys

1. A cash expense entered through the web or a manually invoked Shortcut updates the correct account once and appears in category reports.
2. A supported Wallet event is ingested, validated and attributed; a lost response/retry does not create another expense.
3. The owner asks ChatGPT for balances, then authorizes a specific transaction through MCP; the tool uses the same rules as the web app.
4. Expected salary stays outside available funds until linked receipt; confirmation replay creates no extra money.
5. Sheets history imports with native balances reconciled, transfers paired, and unresolved differences reported.
6. Meal allowance/spending/expiry affects the restricted view without changing unrestricted available funds.

See [financial rules](FINANCIAL_RULES.md) for examples and [open decisions](OPEN_DECISIONS.md) for unresolved definitions.
