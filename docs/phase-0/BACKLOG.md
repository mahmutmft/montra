# Proposed GitHub backlog

Milestones 1 and 2 have live issues below. Later rows remain planning references. `master` is the default branch. Keep fixtures synthetic.

| Draft | Depends on | Acceptance and verification |
| --- | --- | --- |
| [M1-01](https://github.com/mahmutmft/montra/issues/2) — Review native requirements and design | Owner review | Revised Phase 0 docs retain the financial and migration contracts. Review light and dark mockups covering Today, Accounts, Activity, Quick Add, and widgets. Record visual approval before M2. |
| [M2-01](https://github.com/mahmutmft/montra/issues/3) — Add Swift package and exact money/currencies | M1-01 | One library and Swift Testing target, with no third-party dependencies or Apple UI/persistence modules. Validate MKD, EUR, USD, and RSD, exact minor-unit parsing and arithmetic, invalid precision, overflow, and mixed-currency rejection. Run `swift build` and `swift test`. |
| [M2-02](https://github.com/mahmutmft/montra/issues/4) — Add accounts and ledger commands | M2-01 | Give accounts stable identity and currency. Derive balances from validated opening, income, and expense entries. Test missing/invalid accounts, incompatible currencies, positive magnitude rules, rejected-command immutability, repeated command replay, and changed-payload conflicts. Transfers and durable storage are outside this issue. |
| [M2-03](https://github.com/mahmutmft/montra/issues/5) — Run standalone Swift CI | M2-01 | Use a pinned compatible Swift toolchain on a standard hosted runner. PR job runs real build and Swift Testing commands without signing credentials. Verify the workflow surfaces failures and the final PR checks pass. |
| M3-01 — Transfers and reconciliation | M2-02 | Test both transfer legs commit or neither does, exchange amounts and fees remain traceable, and mismatched statement balances surface for review. |
| M4-01 — Restricted funds, debts, and planning | M2-02, M3-01 | Split later into focused issues. Test an allowance and expiry replay, partial repayments distinguished from interest, budget rollover, recurrence catch-up, and forecast-to-receipt separation. |
| M5-01 — Native app and persistence | M1-01, M2-03, M3-01, M4-01, full Xcode | Run on device and simulator. Prove persistence rollback, concurrent replay, reopen/migration, accessibility, and approved manual flows. |
| M5-02 — Wallet automation and widgets | M5-01, physical iPhone, compatible signing | Verify inbox capture, ambiguity, declines and settlement correction before trusted auto-posting. Test app/widget equality, privacy redaction, and Quick Add on the device. |
| M5-03 — Sheets migration and release recovery | M5-01, M5-02 | Preview and reconcile the owner-approved Sheets export, preserve provenance, detect replay, and round-trip full backup/restore. Verify actual daily-use release acceptance. |

For M2, seek independent code review after tests pass, record findings and resolutions on the PR, then request explicit owner merge approval. Existing repository hygiene checks do not replace package CI.
