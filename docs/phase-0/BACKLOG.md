# Proposed GitHub backlog

Prepared 2026-12-01. All items are **drafts for review**, not live issues or implementation authorization. Connected issue/PR searches returned no existing matches before drafting. Recheck for duplicates at publication.

The issue bodies follow AGENTS: context, scope, exclusions, guidance, dependencies, test plan and measurable acceptance criteria. Feature/task titles follow the supplied forms. Labels use only the documented taxonomy; those labels must be created before applying them. No assignee or deadline is invented. Dependencies are local planning references, never fabricated GitHub numbers. Blocked labels must be reassessed when prerequisites are resolved.

Phase 0 discovery of private source data needs approved access/export. Phase 1 feasibility spikes need separately authorized sandbox execution and any provisioning/dependencies. Application, schema and integration issues describe future work only. A design gate inside the ledger issue precedes any schema implementation.

| Draft | Proposed title | Phase | Depends on |
| --- | --- | --- | --- |
| [DRAFT-01](issues/DRAFT-01.md) | [TASK] Adopt reviewed Phase 0 requirements and project context | 0 | Owner review |
| [DRAFT-02](issues/DRAFT-02.md) | [TASK] Resolve financial policy and release-boundary decisions | 0 | DRAFT-01 |
| [DRAFT-03](issues/DRAFT-03.md) | [TASK] Prove Supabase Auth compatibility with the intended ChatGPT MCP client | 1 gate | DRAFT-01, DRAFT-02 |
| [DRAFT-04](issues/DRAFT-04.md) | [TASK] Compare Supabase job execution with Graphile Worker using failure scenarios | 1 gate | DRAFT-01, DRAFT-02 |
| [DRAFT-05](issues/DRAFT-05.md) | [TASK] Verify Apple Pay Shortcut payload and source coverage on the owner device | 1 gate | DRAFT-01, DRAFT-03 |
| [DRAFT-06](issues/DRAFT-06.md) | [TASK] Inventory Google Sheets history and define reconciliation checkpoints | 0 discovery | DRAFT-01 |
| [DRAFT-07](issues/DRAFT-07.md) | [TASK] Configure Montra engineering-template conventions and merge checks | 1 setup | DRAFT-01 |
| [DRAFT-08](issues/DRAFT-08.md) | [TASK] Establish the approved application skeleton and single-owner authentication | 1 | DRAFT-02, DRAFT-03, DRAFT-04, DRAFT-07 |
| [DRAFT-09](issues/DRAFT-09.md) | [FEATURE] Design and implement the reviewed exact-money ledger command boundary | 1 | DRAFT-02, DRAFT-08 |
| [DRAFT-10](issues/DRAFT-10.md) | [FEATURE] Add accounts, payment instruments and manual transaction history | 2 | DRAFT-09 |
| [DRAFT-11](issues/DRAFT-11.md) | [FEATURE] Show a reconciled financial dashboard with separate fund states | 2 | DRAFT-10 |
| [DRAFT-12](issues/DRAFT-12.md) | [FEATURE] Connect ChatGPT to Montra MCP with authorized read tools | 3 | DRAFT-03, DRAFT-11 |
| [DRAFT-13](issues/DRAFT-13.md) | [FEATURE] Add idempotent transaction write tools to Montra MCP | 3 | DRAFT-12, DRAFT-09 |
| [DRAFT-14](issues/DRAFT-14.md) | [FEATURE] Build durable source-event ingestion and exception recovery | 4 | DRAFT-04, DRAFT-13 |
| [DRAFT-15](issues/DRAFT-15.md) | [FEATURE] Integrate manual cash Shortcuts and verified Apple Pay capture | 4 | DRAFT-05, DRAFT-14 |
| [DRAFT-16](issues/DRAFT-16.md) | [FEATURE] Implement a repeatable Sheets migration with owner-reviewed reconciliation | 4 | DRAFT-06, DRAFT-14 |
| [DRAFT-17](issues/DRAFT-17.md) | [FEATURE] Refresh reference FX rates with explicit historical reporting policy | 4 | DRAFT-14, DRAFT-02 |
| [DRAFT-18](issues/DRAFT-18.md) | [FEATURE] Categorize transactions using rules with auditable owner correction | 4 | DRAFT-14 |
| [DRAFT-19](issues/DRAFT-19.md) | [FEATURE] Track expected income and confirm partial receipts without duplication | 5 | DRAFT-13, DRAFT-14 |
| [DRAFT-20](issues/DRAFT-20.md) | [FEATURE] Record loans and partial repayments with separate principal reporting | 5 | DRAFT-13, DRAFT-14 |
| [DRAFT-21](issues/DRAFT-21.md) | [FEATURE] Apply verified student meal allowance, expiry and holiday rules | 5 | DRAFT-02, DRAFT-14 |
| [DRAFT-22](issues/DRAFT-22.md) | [FEATURE] Track budgets and subscriptions with payment matching | 5 | DRAFT-13, DRAFT-14 |
| [DRAFT-23](issues/DRAFT-23.md) | [FEATURE] Deliver scheduled reports and actionable automation/spending alerts | 5 | DRAFT-17, DRAFT-18, DRAFT-19, DRAFT-21, DRAFT-22 |
| [DRAFT-24](issues/DRAFT-24.md) | [FEATURE] Validate mobile PWA, themes and accessible online financial flows | 6 | DRAFT-13, DRAFT-15, DRAFT-16 |
| [DRAFT-25](issues/DRAFT-25.md) | [TASK] Prove backup recovery, security controls and reconciled production cutover | 6 | DRAFT-16, DRAFT-21, DRAFT-24, DRAFT-26 |
| [DRAFT-26](issues/DRAFT-26.md) | [FEATURE] Extend Montra MCP to expected income, loans and repayments | 5 | DRAFT-13, DRAFT-19, DRAFT-20 |

## Publication and branching

The owner authorized publishing these documents through a documentation branch and PR while issue drafts remain uncreated. DRAFT-01 records the documentation acceptance criteria; it can be tracked through this PR without creating a redundant live issue. After review, publish only the approved subset, resolve planning dependency references to real issue links or this documentation PR, and preserve remaining approval gates. Broader feature issues may be split into smaller implementation subissues after schema/API design; retain measurable outcomes and traceability.

Suggested milestones match the roadmap phases. Suggested project columns: Backlog, Todo, In Progress, Review, Done. Priorities express impact and dependency ordering, not a fabricated delivery date. High priority does not authorize skipping financial/security gates.

[Machine-readable issue index](issues/manifest.json) supports checking dependency integrity; individual Markdown bodies are the reviewable source text. No issue creation command has been executed.

## Requirement traceability

| Requirement | Main draft issues | Evidence expected later |
| --- | --- | --- |
| R-01 dashboard / R-02 accounts | DRAFT-09, DRAFT-10, DRAFT-11 | A-01/A-02/A-08/A-13/A-17 and reconciled views |
| R-03 transactions | DRAFT-09, DRAFT-10, DRAFT-13 | Atomic rollback, exact amounts, audit and replay scenarios |
| R-04 ingestion / R-05 automation | DRAFT-04, DRAFT-05, DRAFT-14, DRAFT-15, DRAFT-17, DRAFT-18, DRAFT-23 | Delivery failure, retries, duplicate candidates, catch-up and visible recovery |
| R-06 expected income | DRAFT-19, DRAFT-26 | Partial/replayed confirmation and forecast separation |
| R-07 debts | DRAFT-20, DRAFT-26 | Principal/repayment and corrected outstanding balances |
| R-08 meal funds | DRAFT-02, DRAFT-21 | Verified effective policy, expiry/calendar and unrestricted separation |
| R-09 budgets/subscriptions | DRAFT-22, DRAFT-23 | Scheduled obligation versus actual payment and threshold behavior |
| R-10 MCP | DRAFT-03, DRAFT-12, DRAFT-13, DRAFT-26 | Real target-client connection, permission and command tests |
| R-11 migration | DRAFT-06, DRAFT-16, DRAFT-25 | Source row coverage, repeatability, checkpoints and recoverable cutover |
| R-12 interface | DRAFT-10, DRAFT-11, DRAFT-24 | Mobile/PWA, accessible status, themes and online-only posting |
