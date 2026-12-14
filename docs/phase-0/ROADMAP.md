# Architecture and roadmap

## Architecture

Use a permanent dependency-free SwiftPM library and a Swift Testing target. The financial domain owns amounts, currency validation, account identity, ledger commands, and derived financial results. Use checked integer minor units for posted money, stable command identities, and explicit error outcomes. Rejected commands preserve the existing ledger. Replaying an identical command has one effect and a conflicting replay fails. Durable rollback, persistence, and concurrency require separate adapter evidence.

The iPhone application will link the library. SwiftUI handles interaction, SwiftData is provisional behind the persistence boundary, App Intents feed the same commands, and WidgetKit reads projections from the same calculations. Deliberately keep iOS and persistence imports out of the package. Full Xcode, real device signing, and simulator setup are deferred. The current Mac uses Swift 6.2.3 and Command Line Tools. No software installation or macOS update is part of this plan.

## Milestones and gates

| Milestone | Deliverable and gate |
| --- | --- |
| 1. Requirements and visual direction | Review the revised Phase 0 docs, design visuals, and proposed backlog. Owner approval of the visual direction unlocks Milestone 2. |
| 2. Financial foundation | Money and currencies, account foundations, and local domain ledger for opening balances, income, and expenses. Swift Testing, `swift build`, `swift test`, and standalone GitHub Actions CI. Use issue-linked branches and focused PRs. Independent review before asking the owner to approve a merge. |
| 3. Transfers and reconciliation | Later work. Atomic transfer behavior, settlement differences, statement matching, and historical FX policy and provenance. |
| 4. Restricted funds and planning | Later work. Restricted allowances and expiry, loans and partial/principal repayments, budgets, recurring obligations, expected income, and date-boundary tests. |
| 5. Native daily-use release | Later work, with full Xcode and physical iPhone. Implement approved SwiftUI flows, prove persistence, verify signing and app-to-widget sharing, prove Apple Pay inbox capture and then trusted posting, exercise recovery and reconciled Sheets migration. |

Milestones 3–5 require subsequent authorization. SwiftData must demonstrate atomic saves, single-effect concurrent writes, interruption recovery, and fixture migrations before being adopted. App and widget reporting must agree for the same ledger and time basis. Wallet capture evidence must name the actual device, OS, and issuer/card combination. Apple documents a tap trigger, while Wally reports that declined taps can also fire. Require trusted-card opt-in, complete input, reconciliation, and a usable review and correction path before enabling auto-post. [Apple Shortcuts](https://support.apple.com/en-ae/guide/shortcuts/apd65c67538a/ios) · [Wally’s reported limitations](https://www.watch-my-wallet.com/apple-pay-expense-tracker.html)
