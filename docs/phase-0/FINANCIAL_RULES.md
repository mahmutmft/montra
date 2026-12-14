# Financial rules and acceptance scenarios

Status: revised native iOS planning, 2026-12-14. These contracts apply across the Swift package and future iPhone adapters. Proposed policies remain open where indicated in [Open decisions](OPEN_DECISIONS.md).

## Approved invariants

| ID | Rule |
| --- | --- |
| F-01 | Posted balances derive from validated ledger entries. Any projection/cache is reproducible and reconcilable. |
| F-02 | Financial arithmetic is exact and deterministic. No binary floating-point arithmetic for posted amounts. |
| F-03 | Transfers post all legs atomically; transfers among personal accounts do not constitute income or expense. |
| F-04 | Repeated delivery or confirmation has one financial effect. Idempotency is enforced durably and handles concurrency. |
| F-05 | Financial changes retain actor/source attribution and audit history. |
| F-06 | Expected income is separate from actual funds until confirmed receipt. |
| F-07 | Restricted student meal funds are excluded from unrestricted balances. |
| F-08 | Preserve existing historical records and reconcile migration without duplicate transactions. |

## Proposed policies requiring approval

**Amounts and FX.** Use integer minor units for posted MKD/EUR/USD/RSD amounts and precise decimal rates; serialize monetary values without losing integer precision. Reject unsupported precision instead of silently rounding input. Final storage widths, decimal scales, and limits belong to later design. Propose half-up rounding to two decimal places for displayed MKD conversions, with a documented aggregation order; D-02 must approve this before implementation. Rates carry source, direction, effective date and retrieval time. Preserve actual transaction conversion amounts/fees and historical reporting rates. New reference rates must not rewrite native balances or historical transactions. Revaluation is reported separately from income/expense unless explicitly approved otherwise.

**Balances.** Propose separate posted balance, pending commitments, and available balance. Proposed available balance is posted unrestricted liquid funds less accepted pending outgoing commitments; expected income is excluded and pending incoming funds are not spendable. Avoid subtracting a pending amount again when it posts. Debt receivables are not liquid available funds. Negative balances are displayed truthfully; overdraft and minimum-balance enforcement remain D-01.

**Ledger lifecycle.** Distinguish unposted proposals/pending items from posted entries. Correct posted financial errors using linked reversal/replacement, retaining the original. Category/description corrections may use versioned metadata with audit history rather than reversing money. Refunds link to the original expense where possible and reduce spending under a documented period policy (D-03). Cross-currency journal entries balance through explicitly modeled FX/clearing legs; amounts in unlike currencies are never directly added as if equal.

**Expected income and debts.** A receipt links the expectation and actual income in one operation. Allow partial receipts and a remaining amount; overpayment requires an explicit policy (D-04). Propose treating loan disbursement and principal repayments as asset/liability movements, with interest and fees reported separately. Do not automatically match solely by amount/date when several candidates exist.

**Restricted funds.** Represent allowance and expiry as explicit financial events governed by a versioned rule and effective dates. Do not assume an allowance amount, rollover, holiday source, eligibility, spending order, or expiry instant. D-05 blocks final meal logic. Historical policy changes must not silently recalculate old balances.

**Time.** Preserve event occurrence and receipt timestamps; use the configured reporting timezone (Europe/Skopje by default) for business days and report boundaries. Keep date-only obligations distinct from instants. Define effective local dates for imported rows lacking timezone evidence. A timezone-aware scheduler must handle daylight-saving changes and missed runs without double allowances or recurring payments (D-06).

**Idempotency and duplication.** Scope stable event/request keys by owner and source. Same key plus same payload returns the original outcome; same key plus materially different payload is a conflict. Concurrent requests cannot both post. Similar merchant/time/amount is only a duplicate candidate. A Shortcut-generated UUID must survive retries; it does not deduplicate an independently re-fired trigger or an overlapping bank import. Those require source matching and reconciliation. Decide retention before key expiry can permit replay (D-07).

**Audit.** Record the operation, authenticated actor or integration, attribution, financial effect, timestamp, idempotency reference and relevant links. Do not put bearer tokens or unnecessary raw financial payloads in audit logs. Attribute locally scheduled commands to their rule and due occurrence. An AI category suggestion never directly mutates balances.

## Acceptance scenarios

All amounts and rates below are synthetic examples, not current exchange rates or actual meal policies.

| ID | Given / action | Required result |
| --- | --- | --- |
| A-01 | Cash has 1,000.00 MKD; record 125.50 expense | Cash becomes 874.50; expense is 125.50; one operation and audit record |
| A-02 | Transfer 3,000 MKD from bank 10,000 to cash 1,000 | Balances become 7,000 and 4,000; combined funds unchanged; income/expense unchanged |
| A-03 | Fail after first intended transfer leg | No leg remains posted; no half-transfer balance change |
| A-04 | Send A-01 twice concurrently with the same key | One expense and one balance effect; both responses identify the same operation |
| A-05 | Reuse A-01 key with amount 150.00 | Conflict; original result unchanged |
| A-06 | Two genuine purchases share amount, merchant and minute | Neither is silently discarded; candidate review can retain both |
| A-07 | Expected salary 20,000 MKD; confirm receipt 8,000 twice with same key | Actual income increases once by 8,000; expected remainder is 12,000; expected remainder is not available |
| A-08 | Bank 10,000 MKD, cash 10 EUR, meal 100 MKD, expected 5,000 MKD; reporting rate 60 MKD/EUR | Before holds, unrestricted converted funds are 10,600 MKD; meal and expectation are separate |
| A-09 | Convert 100 EUR into actual received 6,100 MKD with separately charged 10 MKD fee | EUR decreases 100, MKD increases net 6,090; conversion principal is not income; fee is separately classified |
| A-10 | Lend 1,000 MKD, receive principal repayment 400 | Outstanding receivable is 600; proposed principal reports do not invent expense/income |
| A-11 | A configured synthetic meal policy grants 100 and later expires 20 unused | Restricted ledger reflects both events once; unrestricted funds remain unchanged |
| A-12 | Correct expense amount from 125.50 to 120.00 | Original and correction remain traceable; net spending 120; balance restored by 5.50 |
| A-13 | A new FX reference rate arrives tomorrow | Native balances and original amounts are unchanged; report clearly identifies its selected rate basis |
| A-14 | A March/October DST boundary or repeated scheduler invocation occurs | Correct local reporting date; one effect per due occurrence, including retry/catch-up |
| A-15 | Import the same approved export twice | Second import adds no ledger effects; per-account/currency totals reconcile both times |
| A-16 | An unauthorized future integration or a malformed command requests a write | Request denied before financial mutation; security event is recorded without secrets |
| A-17 | Pending outgoing card item later posts | Pending commitment is released/replaced; available funds are not reduced twice |

## Migration contract

Inventory all Sheets tabs, formulas, account/currency mappings, source IDs, opening balances, date conventions, transfers, debts and expected income before mapping. Preserve the original export privately and retain source provenance. Distinguish historical transactions from computed balances to prevent double import. Inconsistent source history requires an owner-reviewed discrepancy report; never silently adjust it to force reconciliation. Opening-balance adjustments, if required, must be explicit and auditable. Use dry run, validation, repeatability, cutover checkpoint, independent backup, and rollback/rebuild plan before accepting Montra as authoritative.

Source rows for domains not yet implemented may be preserved in staging, but staging alone is not completed migration. Final cutover waits until all in-scope domain history has a validated representation and its balances/history reconcile. Do not discard loan/expected-income/restricted records to fit an earlier core milestone.
