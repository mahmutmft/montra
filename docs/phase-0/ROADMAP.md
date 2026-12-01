# Development roadmap

Status: proposed sequence, 2026-12-01. No deadlines or effort estimates are asserted before scope and technical gates are resolved. Only Phase 0 documentation/research is currently authorized.

| Phase | Outcomes | Exit evidence | Draft issues |
| --- | --- | --- | --- |
| 0 — Definition and review | Requirements, financial rules, unresolved decisions, stack comparison, integration feasibility, template review and proposed backlog | Owner reviews this bundle; open gates remain explicit; publish only approved issues/docs | DRAFT-01, DRAFT-02; proposed discovery DRAFT-06 |
| 1 — Feasibility gates and secure foundation | Approved sandbox OAuth/job/device checks; final stack decision; secure single-owner setup; future schema design and ledger implementation | Resource/audience/grants proven or alternative selected; durable retry/catch-up proven; financial invariants and recovery approach reviewed | DRAFT-03, DRAFT-04, DRAFT-05, DRAFT-07, DRAFT-08, DRAFT-09 |
| 2 — Usable financial core | Accounts/instruments, manual cash and other correction entry, transfers, history, basic dashboard and automation status | Native balances reconcile; transfers are atomic and excluded from income/expense; restricted/expected amounts remain separate | DRAFT-10, DRAFT-11 |
| 3 — ChatGPT MCP | Actual owner connection, read tools and validated write tools sharing the core | Real intended ChatGPT surface can read and post once; read-only/revoked/invalid requests fail safely | DRAFT-12, DRAFT-13 |
| 4 — Historical migration and reliable automation | Staged Sheets import, reconciled core accounts, durable source ingestion, cash Shortcut/Apple Pay adapter, categorization and reference FX | Re-import/delivery safe; source discrepancies reviewed; failure/replay controls work; original export retained; incomplete domain history blocks final cutover | DRAFT-14 through DRAFT-18 |
| 5 — Planned and restricted finances | Expected income, loans, meal policy, budgets/subscriptions, reports/alerts and their MCP tools | Partial/duplicate receipt, repayment, expiry/holiday, recurring match and scheduling scenarios pass; staged domain history reconciles | DRAFT-19 through DRAFT-23, DRAFT-26 |
| 6 — Release and recovery | Installable PWA, themes/accessibility, performance, security review and restore drill | Agreed V1 scope and operational gates pass; owner accepts reconciled cutover | DRAFT-24, DRAFT-25 |

MCP is immediately after the usable core, before the broad migration/automation rollout. Research and bounded feasibility checks happen earlier so it is not a late architectural surprise. Add MCP tools for Phase 5 domains as those domains become available; do not claim debt tools work before debt operations exist.

Automation is a core acceptance criterion across the sequence: Phase 1 proves durability, Phase 2 includes visible automation state, Phase 3 supports the conversational workflow, and Phase 4 delivers verified ingestion. A temporary manual core is a development milestone, not the agreed final product. No V1 declaration may bypass the agreed reliable automation requirement without an explicit owner scope change.

Sheets inventory and meal-policy research can proceed early when approved source access is available. Full migration waits for ledger correctness; source data must not force an irreversible schema decision before review. Keep restricted balances represented correctly in the core, even though policy-driven allowance/expiry automation arrives later.

## Proposed release gates

- Approved V1 membership (D-12), financial definitions, supported source coverage and known limitations.
- Synthetic invariant/concurrency/permission tests on real PostgreSQL, with all financial entry points exercising the same commands.
- Verified owner ChatGPT connection with least-privilege read/write grants, revocation and replay protection.
- At least one reliable non-cash route with documented coverage and failure visibility; manual cash capture works.
- Historical per-account/currency reconciliation and repeatable imports; source mismatch resolved explicitly.
- Restricted funds never inflate unrestricted funds, including migrated historical data and policy events.
- Reviewed production access, backups, independent exports, restoration and cutover plan.
- Mobile/PWA accessibility and online-write behavior verified; offline UI must not imply a successful posting.

## Work organization

Use GitHub Projects columns Backlog → Todo → In Progress → Review → Done. Treat phases as proposed milestones, not dates. Publish draft issues only after review and recheck for duplicates. Create the documented labels before applying them. Keep unassigned unless the owner explicitly names an assignee. Use real issue numbers in `feat/<issue>-<slug>` or `fix/<issue>-<slug>` branches; agree a documentation/chore naming extension if desired rather than invent a convention.

Focused PRs use the supplied template, link their issue, list actual checks and risks, and require the available review process. Do not merge solely on AI approval. A solo-owned repository needs an explicit workable merge/review policy; do not configure an impossible required reviewer and later bypass it.
