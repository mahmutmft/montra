# Visual direction for review

The owner approved these boards as a flexible reference on 2026-12-14. Refine layout, appearance, components, and navigation during native implementation.

Montra’s main task is to help the owner answer “What can I spend?” and record an expense quickly. The review boards cover Today in both appearances, Accounts and Activity, the Quick Add sheet, and Home and Lock Screen widgets. All figures are fictional. The boards are static concept images and the specification below governs amounts, labels, and privacy.

## Review boards

- [Today in light and dark](mockups/today.jpg)
- [Accounts, Activity, and Quick Add](mockups/daily-flows.jpg)
- [Home Screen and Lock Screen widgets](mockups/widgets.jpg)

Use one wordmark across screens. The extra accessibility icon on Today, weekday captions in Activity, and decorative widget bars are mockup artifacts. Quick Add is presented as a sheet. In demo data, reconcile the available total with the included accounts and explicitly label any account excluded from that total. The visible widget amounts illustrate opt-in display.

## What Wally does well

| Observed pattern | Montra decision |
| --- | --- |
| An expanded wallet card presents its totals, management, and actions together. Bank sync, history, transfer, and add are reachable while the account is in context. | Place Reconcile and Apple Pay setup in account detail. Launch Add or Transfer with that account already filled in. A separate restricted group signals that its funds have a different purpose. |
| History keeps search, filter/sort, time period, and categories above grouped transactions. An expanded entry reveals its wallet, creation context, and edit actions in place. | Start with search, period, and account. Keep the review inbox prominent when there is work. Show posted amount and source on the row, with original currency, correction links, and settlement status in detail. |
| Setup opens from the receiving wallet, explains the exact Shortcut field mapping, and offers a direct Open Shortcuts action. | Set up from a known account, map one card, open Shortcuts, then show the first test capture and explain what is still unverified. Reveal trusted auto-post only after the coverage and integrity gates. |
| The main navigation keeps Add reachable. Public materials also show category comparisons and recurring items. | Retain one Quick Add flow and use time-period drill-downs, with expected income and restricted balances explicitly outside the main balance. |

Sources are the public [Apple Pay walkthrough and its three iPhone screens](https://www.watch-my-wallet.com/apple-pay-expense-tracker.html), [Wally product site](https://www.watch-my-wallet.com/), and [App Store feature and release history](https://apps.apple.com/us/app/wally-budget-tracker/id6760678640). Research covered public screens, not hands-on app behavior.

## Montra design system

| Role | Light | Dark |
| --- | --- | --- |
| App background | Warm paper `#F6F3EB` | Charcoal green `#111A17` |
| Grouped surface | White `#FFFFFF` | `#1C2924` |
| Primary text | Ink `#172923` | Warm white `#F4F5EE` |
| Accent and primary action | Deep teal `#006857` | Mint `#83D9BE` |

Use SF system text styles, Dynamic Type, tabular balance figures, localized formatting, SF Symbols, and text labels for all meaningful financial states. Start with 4/8/12/16/24/32-point spacing, 16-point page margins and grouped corners, and 44-point minimum touch targets. Use thin separators and restrained semantic tint. Verify contrast, VoiceOver names/order, large-text layout, reduced motion, and any custom warning colors before production UI.

Reusable components are the amount label, account row, transaction row, date group, period selector, review state, chart summary with an accessible text equivalent, and a privacy-redacted balance. Restricted, expected, and pending labels carry their meaning even without color.

- **Today** leads with available balance and today’s spending, followed by monthly income and expenses. Restricted funds and expected income each have their own labeled summary.
- **Accounts** shows original account currencies, posted balance, and reconciliation status. Detail exposes related activity, reconciliation, and automation controls. An incomplete converted total calls out which accounts are excluded pending rates.
- **Activity** groups transactions by date. Rows open details for account, source, original amount and currency, and any linked correction. Review accepts or resolves uncertain captures without silently collapsing similar purchases.
- **Quick Add** starts with a focused amount, offers expense, income, or transfer, and makes recent account and category editable. Transfer shows both accounts and the received amount when needed. One explicit Save action posts.
- **Plan** groups budgets, expected income, recurring payments, and debts. Each distinguishes planned amounts from posted activity.
- **Widgets** include available funds, today’s spending, monthly income/expenses, selected account including student meals, and Quick Add. Start with amounts hidden and use opt-in disclosure plus system redaction. Lock Screen defaults to a shortcut or a redacted summary. Snapshots carry a timestamp and widgets use the app’s report projections. [Apple’s WidgetKit privacy guidance](https://developer.apple.com/documentation/WidgetKit/Creating-a-Widget-Extension)

Review whether the balance hierarchy is clear, the muted palette and typography suit Montra, and Accounts, Activity, and Quick Add lead to the expected next action.
