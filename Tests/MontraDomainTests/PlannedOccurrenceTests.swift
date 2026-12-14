import struct Foundation.Date
import struct Foundation.UUID
import MontraDomain
import Testing

private func money(_ minorUnits: Int64, _ currency: Currency = .mkd) -> Money {
    Money(minorUnits: minorUnits, currency: currency)
}

private func instant(_ day: Int, month: Int = 1) throws -> Date {
    let calendar = try FinancialCalendar(timeZoneIdentifier: "UTC")
    let local = try FinancialDate(month: FinancialMonth(year: 2024, month: month), day: day)
    return try calendar.start(of: local)
}

private func open(_ ledger: inout Ledger, with amount: Money = money(0),
                  kind: Account.Kind = .ordinary) throws -> UUID {
    let account = Account(id: UUID(), name: "Synthetic account", currency: amount.currency, kind: kind)
    try ledger.apply(.open(account, openingBalance: amount), id: UUID(), effectiveAt: instant(1))
    return account.id
}

private func terms(_ kind: PlanTerms.Kind = .expectedIncome, amount: Money = money(20_000),
                   label: String = "Synthetic plan") throws -> PlanTerms {
    try PlanTerms(kind: kind, label: label, amount: amount)
}

private func rule(_ effective: Date, id: UUID = UUID(), day: Int = 31, interval: Int = 1) throws -> MonthlyRuleVersion {
    try MonthlyRuleVersion(id: id, effectiveFrom: effective, calendar: FinancialCalendar(timeZoneIdentifier: "UTC"),
                           dayOfMonth: day, intervalMonths: interval)
}

private func confirmation(_ occurrenceID: PlannedOccurrence.ID, account: UUID, amount: Money) -> PlanConfirmation {
    PlanConfirmation(occurrenceID: occurrenceID, accountID: account, amount: amount, attribution: "Owner")
}

@Test func overlappingCatchUpCreatesOnlyDuePlansWithStableCalendarIDs() throws {
    var ledger = Ledger()
    let account = try open(&ledger, with: money(900))
    let journal = ledger.entries
    let planID = UUID()
    let timing = try rule(instant(1), interval: 2)
    let subscription = try terms(.subscription, amount: money(1_500))
    try ledger.registerRecurringPlan(RecurringPlan(
        id: planID, anchor: FinancialMonth(year: 2024, month: 1), initialRule: timing, terms: subscription
    ))
    let broad = try FinancialPeriod(start: instant(1), end: instant(1, month: 6))
    let preview = try ledger.previewRecurringPlan(planID, in: broad)
    #expect(try preview.map(\.dueAt) == [instant(31), instant(31, month: 3), instant(31, month: 5)])
    #expect(preview.allSatisfy { ledger.plannedPosition(for: $0.id) == nil })

    let first = try ledger.catchUpRecurringPlan(planID, in: broad, recordedAt: instant(31))
    let overlap = try FinancialPeriod(start: instant(15), end: instant(1, month: 6))
    let second = try ledger.catchUpRecurringPlan(planID, in: overlap, recordedAt: instant(31, month: 3))
    #expect((first + second).map(\.occurrence.id) == Array(preview.prefix(2)).map(\.id))
    #expect(try ledger.catchUpRecurringPlan(planID, in: overlap, recordedAt: instant(31, month: 3)).isEmpty)
    #expect(preview.last.flatMap { ledger.plannedPosition(for: $0.id) } == nil)
    #expect(ledger.entries == journal)
    #expect(try ledger.balance(for: account) == money(900))
}

@Test func prospectiveChangesPreservePreviouslyDueTermsAndOccurrenceIdentity() throws {
    var ledger = Ledger()
    let id = UUID()
    let old = try rule(instant(1))
    let newer = try rule(instant(10, month: 2), day: 15)
    let original = try terms(amount: money(500), label: "Old amount")
    let revised = try terms(amount: money(700), label: "New amount")
    try ledger.registerRecurringPlan(RecurringPlan(
        id: id, anchor: FinancialMonth(year: 2024, month: 1), initialRule: old, terms: original
    ))
    let window = try FinancialPeriod(start: instant(1), end: instant(1, month: 4))
    let before = try ledger.previewRecurringPlan(id, in: window)
    #expect(throws: LedgerError.plan(.calendar(.nonProspectiveChange))) {
        try ledger.addRecurringPlanVersion(newer, terms: revised, to: id, recordedAt: instant(11, month: 2))
    }
    try ledger.addRecurringPlanVersion(newer, terms: revised, to: id, recordedAt: instant(10, month: 2))
    let after = try ledger.catchUpRecurringPlan(id, in: window, recordedAt: instant(31, month: 3))
    #expect(after.map(\.occurrence.id) == before.map(\.id))
    #expect(after.map(\.occurrence.sourceVersionID) == [old.id, newer.id, newer.id])
    #expect(after.map(\.remaining) == [money(500), money(700), money(700)])
    #expect(try after.map(\.occurrence.dueAt) == [instant(31), instant(15, month: 2), instant(15, month: 3)])
    #expect(ledger.entries.isEmpty)
}

@Test func expectedIncomeChangesOnlyWhenAnExplicitReceiptPosts() throws {
    var ledger = Ledger()
    let account = try open(&ledger)
    let planID = UUID()
    let planTerms = try terms()
    let due = try instant(31)
    let position = try ledger.plan(id: planID, terms: planTerms, dueAt: due, recordedAt: instant(1))
    let occurrenceID = position.occurrence.id
    #expect(try ledger.balance(for: account) == money(0))

    // A coincident ordinary posting does not select or settle any planned item.
    try ledger.apply(.income(accountID: account, amount: money(8_000)), id: UUID(), effectiveAt: due)
    #expect(ledger.plannedPosition(for: occurrenceID)?.remaining == money(20_000))
    let request = confirmation(occurrenceID, account: account, amount: money(8_000))
    let id = UUID()
    let receipt = try ledger.confirm(request, id: id, effectiveAt: due, recordedAt: due)
    #expect(receipt.entry.kind == .income)
    #expect(receipt.entry.plannedOccurrenceID == occurrenceID)
    #expect(receipt.remainingAfter == money(12_000))
    #expect(try ledger.confirm(request, id: id, effectiveAt: due, recordedAt: due.addingTimeInterval(20)) == receipt)
    #expect(ledger.planConfirmationReceipt(for: id) == receipt)
    #expect(try ledger.plan(id: planID, terms: planTerms, dueAt: due).remaining == money(12_000))
    #expect(throws: LedgerError.plan(.occurrenceConflict(occurrenceID))) {
        try ledger.plan(id: planID, terms: planTerms, dueAt: due.addingTimeInterval(1))
    }
    #expect(throws: LedgerError.commandConflict(id)) {
        try ledger.confirm(confirmation(occurrenceID, account: account, amount: money(8_001)), id: id,
                           effectiveAt: due, recordedAt: due)
    }
    #expect(throws: LedgerError.commandConflict(id)) {
        try ledger.apply(.income(accountID: account, amount: money(8_000)), id: id)
    }
    let invalidID = UUID()
    #expect(throws: LedgerError.plan(.overConfirmation(occurrenceID))) {
        try ledger.confirm(confirmation(occurrenceID, account: account, amount: money(12_001)), id: invalidID,
                           effectiveAt: due, recordedAt: due)
    }
    #expect(ledger.planConfirmationReceipt(for: invalidID) == nil)
    #expect(try ledger.balance(for: account) == money(16_000))
    let final = try ledger.confirm(confirmation(occurrenceID, account: account, amount: money(12_000)), id: invalidID,
                                   effectiveAt: due, recordedAt: due)
    #expect(final.remainingAfter == money(0))
    #expect(try ledger.balance(for: account) == money(28_000))
}

@Test(arguments: [PlanTerms.Kind.payment, .subscription])
func obligationsAndSubscriptionsSupportPartialAndFinalPayments(kind: PlanTerms.Kind) throws {
    var ledger = Ledger()
    let account = try open(&ledger, with: money(4_000, .eur))
    let firstDay = try instant(1)
    let due = try instant(10)
    let planID = UUID()
    try ledger.registerRecurringPlan(RecurringPlan(
        id: planID, anchor: FinancialMonth(year: 2024, month: 1), initialRule: rule(firstDay, day: 10),
        terms: terms(kind, amount: money(3_000, .eur))
    ))
    let window = try FinancialPeriod(start: firstDay, end: instant(11))
    let positions = try ledger.catchUpRecurringPlan(planID, in: window, recordedAt: due)
    let planned = try #require(positions.first)
    let id = planned.occurrence.id
    #expect(try ledger.balance(for: account) == money(4_000, .eur))
    #expect(ledger.entries.count == 1)
    let first = try ledger.confirm(confirmation(id, account: account, amount: money(1_200, .eur)), id: UUID(),
                                   effectiveAt: due, recordedAt: due)
    #expect(first.entry.kind == .expense)
    #expect(first.entry.change == money(-1_200, .eur))
    #expect(first.remainingAfter == money(1_800, .eur))
    try ledger.confirm(confirmation(id, account: account, amount: money(1_800, .eur)), id: UUID(),
                       effectiveAt: due, recordedAt: due)
    #expect(try ledger.balance(for: account) == money(1_000, .eur))
    #expect(ledger.plannedPosition(for: id)?.remaining == money(0, .eur))
}

@Test func confirmationFailuresDoNotPostOrReserveTheCommandID() throws {
    var ledger = Ledger()
    let ordinary = try open(&ledger, with: money(.max))
    let restricted = try open(&ledger, kind: .restricted)
    let foreign = try open(&ledger, with: money(1, .eur))
    let missing = UUID()
    let due = try instant(28)
    let position = try ledger.plan(id: UUID(), terms: terms(amount: money(100)), dueAt: due)
    let id = position.occurrence.id
    let requestID = UUID()
    let journal = ledger.entries
    let cases: [(UUID, Money, LedgerError)] = [
        (missing, money(1), .unknownAccount(missing)),
        (restricted, money(1), .allowance(.restrictedAccountOperation(restricted))),
        (foreign, money(1), .money(.currencyMismatch(expected: .mkd, actual: .eur))),
        (ordinary, money(1, .rsd), .money(.currencyMismatch(expected: .mkd, actual: .rsd))),
        (ordinary, money(0), .nonPositiveAmount),
        (ordinary, money(1), .money(.overflow)),
    ]
    for (account, amount, error) in cases {
        #expect(throws: error) {
            try ledger.confirm(confirmation(id, account: account, amount: amount), id: requestID,
                               effectiveAt: due, recordedAt: due)
        }
        #expect(ledger.entries == journal)
        #expect(ledger.plannedPosition(for: id) == position)
        #expect(ledger.planConfirmationReceipt(for: requestID) == nil)
    }
    #expect(throws: LedgerError.plan(.futureConfirmation)) {
        try ledger.confirm(confirmation(id, account: ordinary, amount: money(1)), id: requestID,
                           effectiveAt: due.addingTimeInterval(1), recordedAt: due)
    }
    let unknown = PlannedOccurrence.ID.oneTime(UUID())
    #expect(throws: LedgerError.plan(.unknownOccurrence(unknown))) {
        try ledger.confirm(confirmation(unknown, account: ordinary, amount: money(1)), id: requestID, recordedAt: due)
    }
    try ledger.apply(.expense(accountID: ordinary, amount: money(1)), id: UUID(), effectiveAt: due)
    try ledger.confirm(confirmation(id, account: ordinary, amount: money(1)), id: requestID, effectiveAt: due, recordedAt: due)
    #expect(ledger.plannedPosition(for: id)?.remaining == money(99))
}

@Test func linkedCorrectionRestoresRemainingAndPostsItsReplacementAtomically() throws {
    var ledger = Ledger()
    let account = try open(&ledger, with: money(50))
    let due = try instant(15)
    let recorded = try instant(20)
    let plan = try ledger.plan(id: UUID(), terms: terms(.payment, amount: money(90)), dueAt: due)
    let planID = plan.occurrence.id
    let originalID = UUID()
    let original = try ledger.confirm(confirmation(planID, account: account, amount: money(70)), id: originalID,
                                      effectiveAt: due, recordedAt: due)
    let before = ledger.entries
    let correctionID = UUID()
    let replacementID = UUID()
    let invalid = Correction(
        originalCommandID: originalID, reason: "Correct amount", attribution: "Owner", effectiveAt: due,
        replacement: .planConfirmation(id: replacementID, confirmation: confirmation(planID, account: account, amount: money(91)))
    )
    #expect(throws: LedgerError.plan(.overConfirmation(planID))) {
        try ledger.apply(invalid, id: correctionID, recordedAt: recorded)
    }
    #expect(ledger.entries == before)
    #expect(ledger.plannedPosition(for: planID)?.remaining == money(20))
    #expect(try ledger.balance(for: account) == money(-20))
    #expect(ledger.planConfirmationReceipt(for: replacementID) == nil)

    let correction = Correction(
        originalCommandID: originalID, reason: "Correct amount", attribution: "Owner", effectiveAt: due,
        replacement: .planConfirmation(id: replacementID, confirmation: confirmation(planID, account: account, amount: money(40)))
    )
    let posted = try ledger.apply(correction, id: correctionID, recordedAt: recorded)
    #expect(posted.reversalEntries.map(\.change) == [money(70)])
    #expect(posted.reversalEntries.map(\.plannedOccurrenceID) == [planID])
    #expect(posted.reversalEntries.map(\.reversesCommandID) == [originalID])
    #expect(posted.replacementEntries.map(\.change) == [money(-40)])
    #expect(ledger.entries.prefix(before.count).elementsEqual(before))
    #expect(ledger.planConfirmationReceipt(for: originalID) == original)
    #expect(try ledger.balance(for: account) == money(10))
    #expect(ledger.plannedPosition(for: planID)?.remaining == money(50))
    #expect(try ledger.apply(correction, id: correctionID, recordedAt: recorded) == posted)
    #expect(throws: LedgerError.alreadyReversed(originalID)) {
        try ledger.apply(correction, id: UUID(), recordedAt: recorded)
    }
}

@Test func backdatedConfirmationCannotOverConfirmAHistoricalPeriod() throws {
    var ledger = Ledger()
    let account = try open(&ledger)
    let paid = try instant(20)
    let reversed = try instant(30)
    let plan = try ledger.plan(id: UUID(), terms: terms(amount: money(100)), dueAt: paid)
    let id = plan.occurrence.id
    let request = confirmation(id, account: account, amount: money(100))
    let originalID = UUID()
    try ledger.confirm(request, id: originalID, effectiveAt: paid, recordedAt: paid)
    let tooEarly = Correction(originalCommandID: originalID, reason: "Reverse", attribution: "Owner",
                              effectiveAt: paid.addingTimeInterval(-1))
    #expect(throws: LedgerError.plan(.correctionBeforeConfirmation)) {
        try ledger.apply(tooEarly, id: UUID(), recordedAt: reversed)
    }
    let reversal = Correction(originalCommandID: originalID, reason: "Reverse", attribution: "Owner", effectiveAt: reversed)
    try ledger.apply(reversal, id: UUID(), recordedAt: reversed)
    #expect(ledger.plannedPosition(for: id)?.remaining == money(100))

    let before = ledger.entries
    #expect(throws: LedgerError.plan(.invalidHistoricalConfirmation(id))) {
        try ledger.confirm(request, id: UUID(), effectiveAt: reversed.addingTimeInterval(-1), recordedAt: reversed)
    }
    #expect(ledger.entries == before)
    #expect(try ledger.balance(for: account) == money(0))
    try ledger.confirm(request, id: UUID(), effectiveAt: reversed, recordedAt: reversed)
    #expect(ledger.plannedPosition(for: id)?.remaining == money(0))
}

@Test func materializedOccurrenceRemainsInItsOriginalWindowAtAnExactRuleCutover() throws {
    var ledger = Ledger()
    let ruleID = UUID()
    let start = try instant(1)
    let cutover = try instant(10)
    let original = try terms(.subscription, amount: money(500))
    try ledger.registerRecurringPlan(
        RecurringPlan(id: ruleID, anchor: try FinancialMonth(year: 2024, month: 1),
                      initialRule: try rule(start, day: 10), terms: original)
    )
    let historical = try FinancialPeriod(start: cutover, end: instant(11))
    let caught = try ledger.catchUpRecurringPlan(ruleID, in: historical, recordedAt: cutover)
    let created = try #require(caught.first)
    try ledger.addRecurringPlanVersion(rule(cutover, day: 15), terms: terms(.subscription, amount: money(600)),
                                       to: ruleID, recordedAt: cutover)

    let shifted = try FinancialPeriod(start: instant(15), end: instant(16))
    let recorded = try ledger.previewRecurringPlan(ruleID, in: historical)
    #expect(recorded == [created.occurrence])
    #expect(try ledger.previewRecurringPlan(ruleID, in: shifted).isEmpty)
    #expect(try ledger.catchUpRecurringPlan(ruleID, in: shifted, recordedAt: instant(16)).isEmpty)
    let future = try FinancialPeriod(start: instant(1, month: 2), end: instant(1, month: 3))
    let next = try ledger.previewRecurringPlan(ruleID, in: future)
    #expect(try next.map(\.dueAt) == [instant(15, month: 2)])
    #expect(next.map(\.terms.amount) == [money(600)])
    #expect(ledger.entries.isEmpty)
}
