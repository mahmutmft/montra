import struct Foundation.Date
import struct Foundation.UUID
import MontraDomain
import Testing

private func money(_ amount: Int64, _ currency: Currency = .mkd) -> Money {
    Money(minorUnits: amount, currency: currency)
}

private func date(_ day: Int, month: Int = 1, year: Int = 2024) throws -> FinancialDate {
    try FinancialDate(month: FinancialMonth(year: year, month: month), day: day)
}

private func at(_ day: Int, month: Int = 1, calendar: FinancialCalendar) throws -> Date {
    try calendar.start(of: date(day, month: month))
}

private func restricted(_ ledger: inout Ledger, at instant: Date) throws -> UUID {
    let account = Account(id: UUID(), name: "Restricted", currency: .mkd, kind: .restricted)
    try ledger.apply(.open(account, openingBalance: money(0)), id: UUID(), effectiveAt: instant)
    return account.id
}

private func version(
    calendar: FinancialCalendar, effectiveFrom: Date, dates: Set<FinancialDate>,
    amount: Money = money(1_000), expiry: AllowanceExpiry = .afterLocalDays(5)
) throws -> AllowanceRuleVersion {
    try AllowanceRuleVersion(id: UUID(), effectiveFrom: effectiveFrom, amount: amount,
                            calendar: calendar, grantDates: dates, expiry: expiry)
}

@Test func partialSpendingConsumesEarliestExpiryAndLeavesOrdinaryFundsAlone() throws {
    let calendar = try FinancialCalendar()
    let first = try at(1, calendar: calendar)
    let second = try at(2, calendar: calendar)
    var ledger = Ledger()
    let accountID = try restricted(&ledger, at: first)
    let ordinary = Account(id: UUID(), name: "Ordinary", currency: .mkd)
    try ledger.apply(.open(ordinary, openingBalance: money(500)), id: UUID(), effectiveAt: first)
    let long = AllowanceProgram(id: UUID(), accountID: accountID,
                               initialVersion: try version(calendar: calendar, effectiveFrom: first, dates: [date(1)]))
    let short = AllowanceProgram(id: UUID(), accountID: accountID,
                                initialVersion: try version(calendar: calendar, effectiveFrom: second, dates: [date(2)],
                                                            expiry: .afterLocalDays(2)))
    try ledger.registerAllowance(long)
    try ledger.registerAllowance(short)
    try ledger.catchUpAllowance(long.id, through: second, recordedAt: second)
    try ledger.catchUpAllowance(short.id, through: second, recordedAt: second)
    let id = UUID()
    let spend = RestrictedSpend(accountID: accountID, amount: money(1_300), effectiveAt: second)
    let receipt = try ledger.apply(spend, id: id, recordedAt: second)
    #expect(receipt.allocations.map(\.grantID.programID) == [short.id, long.id])
    #expect(receipt.allocations.map(\.amount) == [money(1_000), money(300)])
    #expect(receipt.entry.kind == .restrictedSpend)
    #expect(!receipt.entry.kind.isOrdinaryExpense)
    #expect(try ledger.balance(for: ordinary.id) == money(500))
    #expect(try ledger.balance(for: accountID) == money(700))
    #expect(try ledger.restrictedSpendableBalance(for: accountID, at: second) == money(700))
    #expect(try ledger.apply(spend, id: id, recordedAt: second.addingTimeInterval(1)) == receipt)
    #expect(ledger.restrictedSpendReceipt(for: id) == receipt)
    #expect(ledger.grants(for: accountID).map(\.remaining) == [money(0), money(700)])
    let changed = RestrictedSpend(accountID: accountID, amount: money(1_301), effectiveAt: second)
    #expect(throws: LedgerError.commandConflict(id)) { try ledger.apply(changed, id: id, recordedAt: second) }
}

@Test func equalExpiryAndGrantTimeUseStableProgramIdentity() throws {
    let calendar = try FinancialCalendar()
    let first = try at(1, calendar: calendar)
    var ledger = Ledger()
    let accountID = try restricted(&ledger, at: first)
    let firstID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000001"))
    let secondID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000002"))
    for id in [secondID, firstID] {
        let rule = try version(calendar: calendar, effectiveFrom: first, dates: [date(1)])
        try ledger.registerAllowance(AllowanceProgram(id: id, accountID: accountID, initialVersion: rule))
        try ledger.catchUpAllowance(id, through: first, recordedAt: first)
    }
    let receipt = try ledger.apply(
        RestrictedSpend(accountID: accountID, amount: money(1), effectiveAt: first),
        id: UUID(), recordedAt: first
    )
    #expect(receipt.allocations.map(\.grantID.programID) == [firstID])
}

@Test func catchUpPostsMissedGrantAndExpiryOnceAndHonorsTheLocalCutoff() throws {
    let calendar = try FinancialCalendar()
    let first = try at(30, month: 3, calendar: calendar)
    let lastSpend = try date(31, month: 3)
    let cutoff = try at(1, month: 4, calendar: calendar)
    let before = cutoff.addingTimeInterval(-1)
    var ledger = Ledger()
    let accountID = try restricted(&ledger, at: first)
    let program = AllowanceProgram(
        id: UUID(), accountID: accountID,
        initialVersion: try version(calendar: calendar, effectiveFrom: first, dates: [date(30, month: 3)],
                                    expiry: .afterLastSpendDate(lastSpend))
    )
    try ledger.registerAllowance(program)
    let grant = try ledger.catchUpAllowance(program.id, through: before, recordedAt: before)
    #expect(grant.map(\.kind) == [.restrictedGrant])
    #expect(try ledger.restrictedSpendableBalance(for: accountID, at: before) == money(1_000))
    #expect(try ledger.restrictedSpendableBalance(for: accountID, at: cutoff) == money(0))
    let expired = try ledger.catchUpAllowance(program.id, through: cutoff, recordedAt: cutoff)
    #expect(expired.map(\.effectiveAt) == [cutoff])
    #expect(expired.map(\.change) == [money(-1_000)])
    #expect(try ledger.catchUpAllowance(program.id, through: cutoff, recordedAt: cutoff).isEmpty)

    var fresh = Ledger()
    let freshAccount = try restricted(&fresh, at: first)
    try fresh.registerAllowance(AllowanceProgram(id: program.id, accountID: freshAccount,
                                                initialVersion: try #require(program.versions.first)))
    let missed = try fresh.catchUpAllowance(program.id, through: cutoff, recordedAt: cutoff)
    #expect(missed.map(\.kind) == [.restrictedGrant, .restrictedExpiry])
    #expect(missed.map(\.effectiveAt) == [first, cutoff])
    #expect(missed.first?.allowanceGrantID == expired.first?.allowanceGrantID)
    #expect(try fresh.balance(for: freshAccount) == money(0))
}

@Test func updatesPreservePastAmountsExpiryAndOmittedGrantDates() throws {
    let calendar = try FinancialCalendar()
    let first = try at(1, calendar: calendar)
    let change = try at(2, calendar: calendar)
    let finish = try at(5, calendar: calendar)
    var ledger = Ledger()
    let accountID = try restricted(&ledger, at: first)
    let old = try version(calendar: calendar, effectiveFrom: first, dates: [date(1), date(2), date(3)])
    let new = try version(calendar: calendar, effectiveFrom: change, dates: [date(1), date(3)],
                          amount: money(500), expiry: .afterLocalDays(1))
    let program = AllowanceProgram(id: UUID(), accountID: accountID, initialVersion: old)
    try ledger.registerAllowance(program)
    try ledger.catchUpAllowance(program.id, through: first, recordedAt: first)
    #expect(throws: LedgerError.allowance(.nonProspectiveVersion)) {
        try ledger.addAllowanceVersion(new, to: program.id, recordedAt: finish)
    }
    try ledger.addAllowanceVersion(new, to: program.id, recordedAt: change)
    let applied = try ledger.catchUpAllowance(program.id, through: finish, recordedAt: finish)
    #expect(applied.map(\.change) == [money(500), money(-500)])
    #expect(ledger.allowanceProgram(for: program.id)?.versions.map(\.id) == [old.id, new.id])
    let grants = ledger.grants(for: accountID)
    #expect(grants.map(\.ruleVersionID) == [new.id, old.id])
    #expect(grants.map(\.amount) == [money(500), money(1_000)])
    #expect(try grants.map(\.expiresAt) == [at(4, calendar: calendar), at(6, calendar: calendar)])
    #expect(try ledger.balance(for: accountID) == money(1_000))
}

@Test func invalidOperationsCannotBypassRestrictedAllocations() throws {
    let calendar = try FinancialCalendar()
    let first = try at(1, calendar: calendar)
    let expiry = try at(2, calendar: calendar)
    var ledger = Ledger()
    let accountID = try restricted(&ledger, at: first)
    let ordinary = Account(id: UUID(), name: "Ordinary", currency: .mkd)
    try ledger.apply(.open(ordinary, openingBalance: money(900)), id: UUID(), effectiveAt: first)
    let rule = try version(calendar: calendar, effectiveFrom: first, dates: [date(1)], expiry: .afterLocalDays(1))
    let program = AllowanceProgram(id: UUID(), accountID: accountID, initialVersion: rule)
    try ledger.registerAllowance(program)
    try ledger.catchUpAllowance(program.id, through: first, recordedAt: first)
    let journal = ledger.entries
    let grants = ledger.grants(for: accountID)
    let id = UUID()

    #expect(throws: LedgerError.allowance(.restrictedOpeningBalance)) {
        try ledger.apply(.open(Account(id: UUID(), name: "Invalid", currency: .mkd, kind: .restricted),
                               openingBalance: money(1)), id: id)
    }
    #expect(throws: LedgerError.allowance(.restrictedAccountOperation(accountID))) {
        try ledger.apply(.income(accountID: accountID, amount: money(1)), id: id)
    }
    #expect(throws: LedgerError.allowance(.restrictedAccountOperation(accountID))) {
        try ledger.apply(.expense(accountID: accountID, amount: money(1)), id: id)
    }
    for (from, to) in [(accountID, ordinary.id), (ordinary.id, accountID)] {
        #expect(throws: LedgerError.allowance(.restrictedAccountOperation(accountID))) {
            try ledger.apply(Transfer(sourceAccountID: from, destinationAccountID: to,
                                      sent: money(1), received: money(1)), id: id)
        }
    }
    #expect(throws: LedgerError.money(.currencyMismatch(expected: .mkd, actual: .eur))) {
        try ledger.apply(RestrictedSpend(accountID: accountID, amount: money(1, .eur), effectiveAt: first), id: id)
    }
    for (value, time) in [(1_001, first), (1, expiry)] {
        #expect(throws: LedgerError.allowance(.insufficientEligibleFunds)) {
            try ledger.apply(RestrictedSpend(accountID: accountID, amount: money(Int64(value)), effectiveAt: time), id: id)
        }
    }
    #expect(throws: LedgerError.allowance(.cutoffAfterAuditTime)) {
        try ledger.catchUpAllowance(program.id, through: expiry, recordedAt: first)
    }
    #expect(ledger.entries == journal)
    #expect(ledger.grants(for: accountID) == grants)
    #expect(ledger.restrictedSpendReceipt(for: id) == nil)
    #expect(try ledger.balance(for: accountID) == money(1_000))
    #expect(try ledger.balance(for: ordinary.id) == money(900))
}

@Test func failedCatchUpRollsBackAllGrantsAndLeavesRetryUnreserved() throws {
    let calendar = try FinancialCalendar()
    let first = try at(1, calendar: calendar)
    let second = try at(2, calendar: calendar)
    var ledger = Ledger()
    let accountID = try restricted(&ledger, at: first)
    let program = AllowanceProgram(
        id: UUID(), accountID: accountID,
        initialVersion: try version(calendar: calendar, effectiveFrom: first, dates: [date(1), date(2)], amount: money(.max))
    )
    try ledger.registerAllowance(program)
    let baseline = ledger.entries
    #expect(throws: LedgerError.money(.overflow)) {
        try ledger.catchUpAllowance(program.id, through: second, recordedAt: second)
    }
    #expect(ledger.entries == baseline)
    #expect(ledger.grants(for: accountID).isEmpty)
    let retry = try ledger.catchUpAllowance(program.id, through: first, recordedAt: second)
    #expect(retry.map(\.change) == [money(.max)])
}

@Test func backdatedCorrectionReallocatesThenReexpiresOnlyTheRestoredRemainder() throws {
    let calendar = try FinancialCalendar()
    let grantDate = try at(1, calendar: calendar)
    let expiry = try at(2, calendar: calendar)
    let audit = try at(3, calendar: calendar)
    var ledger = Ledger()
    let accountID = try restricted(&ledger, at: grantDate)
    let rule = try version(calendar: calendar, effectiveFrom: grantDate, dates: [date(1)], expiry: .afterLocalDays(1))
    let program = AllowanceProgram(id: UUID(), accountID: accountID, initialVersion: rule)
    try ledger.registerAllowance(program)
    try ledger.catchUpAllowance(program.id, through: grantDate, recordedAt: grantDate)
    let originalID = UUID()
    let original = try ledger.apply(RestrictedSpend(accountID: accountID, amount: money(800), effectiveAt: grantDate),
                                    id: originalID, recordedAt: grantDate)
    let expired = try ledger.catchUpAllowance(program.id, through: expiry, recordedAt: expiry)
    #expect(expired.map(\.change) == [money(-200)])
    let before = ledger.entries
    let originalGrant = try #require(ledger.grants(for: accountID).first)
    let id = UUID()
    let invalid = Correction(originalCommandID: originalID, reason: "Change amount", attribution: "Owner",
                             effectiveAt: grantDate,
                             replacement: .restrictedSpend(id: UUID(), accountID: accountID, amount: money(801)))
    #expect(throws: LedgerError.allowance(.insufficientEligibleFunds)) { try ledger.apply(invalid, id: id, recordedAt: audit) }
    #expect(ledger.entries == before)
    #expect(ledger.grants(for: accountID) == [originalGrant])

    let correction = Correction(originalCommandID: originalID, reason: "Change amount", attribution: "Owner",
                                effectiveAt: grantDate,
                                replacement: .restrictedSpend(id: UUID(), accountID: accountID, amount: money(600)))
    let receipt = try ledger.apply(correction, id: id, recordedAt: audit)
    #expect(receipt.reversalEntries.map(\.change) == [money(800)])
    #expect(receipt.replacementEntries.map(\.change) == [money(-600)])
    #expect(receipt.adjustmentEntries.map(\.change) == [money(-200)])
    #expect(receipt.adjustmentEntries.map(\.effectiveAt) == [expiry])
    #expect(ledger.restrictedSpendReceipt(for: originalID) == original)
    #expect(ledger.entries.prefix(before.count).elementsEqual(before))
    #expect(ledger.grants(for: accountID) == [originalGrant])
    #expect(try ledger.balance(for: accountID) == money(0))
    #expect(try ledger.apply(correction, id: id, recordedAt: audit) == receipt)
    #expect(try ledger.catchUpAllowance(program.id, through: audit, recordedAt: audit).isEmpty)
}

@Test func lateCorrectionDoesNotBackdateReexpiryWhenCatchUpWasMissed() throws {
    let calendar = try FinancialCalendar()
    let grantDate = try at(1, calendar: calendar)
    let expiry = try at(2, calendar: calendar)
    let audit = try at(3, calendar: calendar)
    var ledger = Ledger()
    let accountID = try restricted(&ledger, at: grantDate)
    let program = AllowanceProgram(
        id: UUID(), accountID: accountID,
        initialVersion: try version(calendar: calendar, effectiveFrom: grantDate, dates: [date(1)], expiry: .afterLocalDays(1))
    )
    try ledger.registerAllowance(program)
    try ledger.catchUpAllowance(program.id, through: grantDate, recordedAt: grantDate)
    let original = UUID()
    try ledger.apply(RestrictedSpend(accountID: accountID, amount: money(800), effectiveAt: grantDate),
                     id: original, recordedAt: grantDate)

    let receipt = try ledger.apply(
        Correction(originalCommandID: original, reason: "Reverse after expiry", attribution: "Owner"),
        id: UUID(), recordedAt: audit
    )
    #expect(receipt.adjustmentEntries.map(\.change) == [money(-200), money(-800)])
    #expect(receipt.adjustmentEntries.map(\.effectiveAt) == [expiry, audit])
    let historical = try ledger.reconcile(
        StatementComparison(accountID: accountID, cutoff: expiry, statementBalance: money(0), provenance: "Fixture"),
        id: UUID(), recordedAt: audit
    )
    #expect(historical.discrepancy == money(0))
    #expect(try ledger.balance(for: accountID) == money(0))
    #expect(try ledger.catchUpAllowance(program.id, through: audit, recordedAt: audit).isEmpty)
}

@Test func futureAndOutOfOrderSpendCannotChangePreviouslyAllocatedGrants() throws {
    let calendar = try FinancialCalendar()
    let first = try at(1, calendar: calendar)
    let second = try at(2, calendar: calendar)
    var ledger = Ledger()
    let accountID = try restricted(&ledger, at: first)
    let rule = try version(calendar: calendar, effectiveFrom: first, dates: [date(1)])
    let program = AllowanceProgram(id: UUID(), accountID: accountID, initialVersion: rule)
    try ledger.registerAllowance(program)
    try ledger.catchUpAllowance(program.id, through: first, recordedAt: first)

    let later = RestrictedSpend(accountID: accountID, amount: money(400), effectiveAt: second)
    let id = UUID()
    #expect(throws: LedgerError.allowance(.futureRestrictedPosting)) {
        try ledger.apply(later, id: id, recordedAt: first)
    }
    try ledger.apply(later, id: id, recordedAt: second)
    let prior = ledger.entries
    #expect(throws: LedgerError.allowance(.historicalSpendRequiresCorrection)) {
        try ledger.apply(RestrictedSpend(accountID: accountID, amount: money(10), effectiveAt: first),
                         id: UUID(), recordedAt: second)
    }
    #expect(ledger.entries == prior)
    #expect(ledger.grants(for: accountID).map(\.remaining) == [money(600)])
}
