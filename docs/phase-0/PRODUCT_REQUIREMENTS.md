# Product requirements

Montra is an iPhone-first, local-first personal finance app. Daily use works offline. It has no mandatory sign-in, backend, subscription, advertising, account cap, or paid dependency. Personal use comes first. CloudKit and ChatGPT MCP are deferred until the local app is stable.

## Daily-use release

| Area | Required behavior |
| --- | --- |
| Accounts | Unlimited cash, banking, card/liability, service, and restricted wallets. Record opening balances, archive accounts, keep per-account history, and reconcile against actual balances. Debit cards can map to their funding account. |
| Transactions | Income, expense, and transfer with original currency, custom categories, fast manual entry, history search and filters, traceable corrections, and duplicate review. |
| Currency and reporting | MKD, EUR, USD, RSD. Defaults are MKD and Europe/Skopje, both configurable. Never infer missing account mappings or exchange rates. Keep available balance, net worth, cash flow, and forecasts distinct. Provide period, category, and account analytics. |
| Automation | Prove Wallet-to-Shortcuts capture in an unconfirmed inbox. After safeguards pass on supported cards, offer account-level trusted auto-posting. Incomplete, ambiguous, unmapped, or apparently repeated events go to review. Correct declines, refunds, and settlement differences and reconcile against actual balances. |
| Planning | Basic monthly budgets, recurring payments and subscriptions, expected income and receipt confirmation, debts and loans with partial repayments. Keep expected amounts outside actual available funds. Distinguish principal from interest and fees. |
| Restricted funds | Separate balance and activity. Configure allowance schedules, effective dates, and expiry. Exclude restricted activity from ordinary funds and cash-flow totals. |
| Widgets | Home Screen available balance, today’s spending, monthly income and expenses, configurable account including student meals, and Quick Add. Lock Screen Quick Add and optional privacy-controlled summary. |
| Data ownership | CSV import/export, versioned full backup and tested restore. Preserve Google Sheets history through preview, provenance, duplicate detection, discrepancy review, and reconciliation. |

The [financial rules](FINANCIAL_RULES.md) govern every entry point. Production iOS screens require approval of the visual direction. Savings goals, receipt attachments, advanced forecasts, sync, and MCP can follow once the daily-use release is stable.
