import struct Foundation.Date
import struct Foundation.UUID
import MontraDomain
import Testing

private func money(_ minorUnits: Int64, _ currency: Currency = .mkd) -> Money {
    Money(minorUnits: minorUnits, currency: currency)
}

private func instant(_ seconds: Double) -> Date {
    Date(timeIntervalSinceReferenceDate: seconds)
}

private func open(_ ledger: inout Ledger, with amount: Money, kind: Account.Kind = .ordinary) throws -> UUID {
    let account = Account(id: UUID(), name: "Cash", currency: amount.currency, kind: kind)
    try ledger.apply(.open(account, openingBalance: amount), id: UUID(), effectiveAt: instant(1))
    return account.id
}

private func originate(
    _ ledger: inout Ledger, accountID: UUID, direction: Loan.Direction, amount: Money,
    effectiveAt: Date = instant(10)
) throws -> DebtReceipt {
    let loan = Loan(id: UUID(), direction: direction, currency: amount.currency, counterparty: "Synthetic counterparty")
    return try ledger.apply(.originate(loan, accountID: accountID, principal: amount, attribution: "Owner"),
                            id: UUID(), effectiveAt: effectiveAt)
}

private func repayment(
    _ loanID: UUID, accountID: UUID, principal: Money, interest: Money? = nil, fee: Money? = nil
) -> DebtCommand {
    .repay(DebtRepayment(loanID: loanID, accountID: accountID, principal: principal,
                         interest: interest, fee: fee, attribution: "Owner"))
}

@Test(arguments: Currency.allCases)
func receivablesSupportPartialAndFinalRepaymentInNativeCurrency(_ currency: Currency) throws {
    var ledger = Ledger()
    let account = try open(&ledger, with: money(2_000, currency))
    let origin = try originate(&ledger, accountID: account, direction: .receivable, amount: money(1_000, currency))
    let loanID = origin.loanID

    #expect(origin.principalChange == money(1_000, currency))
    #expect(origin.entries.map(\.change) == [money(-1_000, currency)])
    #expect(try ledger.balance(for: account) == money(1_000, currency))
    #expect(ledger.debtPosition(for: loanID)?.loan.direction == .receivable)

    let first = try ledger.apply(repayment(loanID, accountID: account, principal: money(400, currency)),
                                 id: UUID(), effectiveAt: instant(20))
    #expect(first.outstandingPrincipalAfter == money(600, currency))
    #expect(first.originationCommandID == origin.commandID)
    #expect(first.entries.first?.loanID == loanID)
    #expect(try ledger.balance(for: account) == money(1_400, currency))
    #expect(ledger.debtPosition(for: loanID)?.status == .open)

    let last = try ledger.apply(repayment(loanID, accountID: account, principal: money(600, currency)),
                                id: UUID(), effectiveAt: instant(30))
    #expect(last.outstandingPrincipalAfter == money(0, currency))
    #expect(ledger.debtPosition(for: loanID)?.status == .settled)
    #expect(try ledger.balance(for: account) == money(2_000, currency))
    #expect(ledger.entries.allSatisfy { !$0.kind.isOrdinaryIncome && !$0.kind.isOrdinaryExpense })

    #expect(throws: LedgerError.debt(.principalOverpayment(loanID))) {
        try ledger.apply(repayment(loanID, accountID: account, principal: money(1, currency)),
                         id: UUID(), effectiveAt: instant(30))
    }
}

@Test(arguments: [Loan.Direction.receivable, .liability])
func interestAndExplicitFeesHaveSeparateCashFlowClassifications(direction: Loan.Direction) throws {
    var ledger = Ledger()
    let account = try open(&ledger, with: money(1_000))
    let origin = try originate(&ledger, accountID: account, direction: direction, amount: money(1_000))
    let receives = direction == .receivable
    let initialCash: Int64 = receives ? 0 : 2_000
    #expect(try ledger.balance(for: account) == money(initialCash))

    let first = try ledger.apply(
        repayment(origin.loanID, accountID: account, principal: money(100), interest: money(10), fee: money(2)),
        id: UUID(), effectiveAt: instant(20)
    )
    #expect(first.entries.map(\.kind) == [.debtPrincipal, receives ? .debtInterestReceived : .debtInterestPaid, .debtFee])
    #expect(first.entries.map(\.change.minorUnits) == (receives ? [100, 10, -2] : [-100, -10, -2]))
    #expect(first.entries.filter { $0.kind.isOrdinaryIncome }.map(\.change.minorUnits) == (receives ? [10] : []))
    #expect(first.entries.filter { $0.kind.isOrdinaryExpense }.map(\.change.minorUnits) == (receives ? [-2] : [-10, -2]))
    #expect(try ledger.balance(for: account) == money(initialCash + (receives ? 108 : -112)))
    #expect(ledger.debtPosition(for: origin.loanID)?.outstandingPrincipal == money(900))

    try ledger.apply(repayment(origin.loanID, accountID: account, principal: money(900)),
                     id: UUID(), effectiveAt: instant(30))
    #expect(ledger.debtPosition(for: origin.loanID)?.status == .settled)
    #expect(try ledger.balance(for: account) == money(receives ? 1_008 : 988))
}

@Test func invalidAmountsCurrenciesAndAccountsNeverChangeTheLoanOrCash() throws {
    var ledger = Ledger()
    let account = try open(&ledger, with: money(100))
    let foreign = try open(&ledger, with: money(100, .eur))
    let restricted = try open(&ledger, with: money(0), kind: .restricted)
    let origin = try originate(&ledger, accountID: account, direction: .liability, amount: money(500))
    let loanID = origin.loanID
    let missing = UUID()
    let journal = ledger.entries
    let id = UUID()
    let cases: [(DebtCommand, LedgerError)] = [
        (repayment(missing, accountID: account, principal: money(20)), .debt(.unknownLoan(missing))),
        (repayment(loanID, accountID: missing, principal: money(20)), .unknownAccount(missing)),
        (repayment(loanID, accountID: restricted, principal: money(20)), .allowance(.restrictedAccountOperation(restricted))),
        (repayment(loanID, accountID: account, principal: money(0)), .nonPositiveAmount),
        (repayment(loanID, accountID: account, principal: money(501)), .debt(.principalOverpayment(loanID))),
        (repayment(loanID, accountID: account, principal: money(20, .eur)),
         .money(.currencyMismatch(expected: .mkd, actual: .eur))),
        (repayment(loanID, accountID: account, principal: money(20), fee: money(1, .eur)),
         .money(.currencyMismatch(expected: .mkd, actual: .eur))),
        (repayment(loanID, accountID: account, principal: money(20), interest: money(1, .usd)),
         .money(.currencyMismatch(expected: .mkd, actual: .usd))),
        (repayment(loanID, accountID: foreign, principal: money(20)),
         .money(.currencyMismatch(expected: .mkd, actual: .eur))),
    ]
    for (command, error) in cases {
        #expect(throws: error) { try ledger.apply(command, id: id, effectiveAt: instant(20)) }
        #expect(ledger.entries == journal)
        #expect(ledger.debtReceipt(for: id) == nil)
        #expect(ledger.debtPosition(for: loanID)?.outstandingPrincipal == money(500))
        #expect(try ledger.balance(for: account) == money(600))
    }
    try ledger.apply(repayment(loanID, accountID: account, principal: money(20)), id: id, effectiveAt: instant(20))
    #expect(ledger.debtPosition(for: loanID)?.outstandingPrincipal == money(480))
}

@Test func debtCommandsReplayOnceAndConflictAcrossTheSharedCommandIndex() throws {
    var ledger = Ledger()
    let account = try open(&ledger, with: money(0))
    let loan = Loan(id: UUID(), direction: .liability, currency: .mkd, counterparty: "Synthetic lender")
    let originID = UUID()
    let opening = DebtCommand.originate(loan, accountID: account, principal: money(500), attribution: "Owner")
    let origin = try ledger.apply(opening, id: originID, effectiveAt: instant(10), recordedAt: instant(11))
    let id = UUID()
    let request = repayment(loan.id, accountID: account, principal: money(50), interest: money(2))
    let first = try ledger.apply(request, id: id, effectiveAt: instant(20), recordedAt: instant(21))
    try ledger.apply(request, id: UUID(), effectiveAt: instant(20), recordedAt: instant(22))
    let journal = ledger.entries

    #expect(try ledger.apply(opening, id: originID, effectiveAt: instant(10), recordedAt: instant(30)) == origin)
    #expect(try ledger.apply(request, id: id, effectiveAt: instant(20), recordedAt: instant(30)) == first)
    #expect(ledger.debtReceipt(for: id) == first)
    #expect(throws: LedgerError.debt(.duplicateLoan(loan.id))) { try ledger.apply(opening, id: UUID()) }
    #expect(throws: LedgerError.commandConflict(id)) { try ledger.apply(request, id: id, effectiveAt: instant(22)) }
    #expect(throws: LedgerError.commandConflict(id)) {
        try ledger.apply(repayment(loan.id, accountID: account, principal: money(51), interest: money(2)),
                         id: id, effectiveAt: instant(20))
    }
    #expect(throws: LedgerError.commandConflict(id)) {
        try ledger.apply(.income(accountID: account, amount: money(1)), id: id)
    }
    let openingEntry = try #require(journal.first)
    #expect(throws: LedgerError.commandConflict(openingEntry.commandID)) {
        try ledger.apply(request, id: openingEntry.commandID)
    }
    #expect(ledger.entries == journal)
    #expect(ledger.debtPosition(for: loan.id)?.outstandingPrincipal == money(400))
}

@Test func cashOverflowOnALaterLegDoesNotPostAnyDebtLeg() throws {
    var ledger = Ledger()
    let account = try open(&ledger, with: money(.max))
    let loan = Loan(id: UUID(), direction: .liability, currency: .mkd, counterparty: "Synthetic lender")
    let invalidID = UUID()
    #expect(throws: LedgerError.money(.overflow)) {
        try ledger.apply(.originate(loan, accountID: account, principal: money(1), attribution: "Owner"),
                         id: invalidID, effectiveAt: instant(10))
    }
    #expect(ledger.debtPosition(for: loan.id) == nil)
    #expect(ledger.debtReceipt(for: invalidID) == nil)

    let origin = try originate(&ledger, accountID: account, direction: .receivable, amount: money(5))
    let journal = ledger.entries
    let id = UUID()
    #expect(throws: LedgerError.money(.overflow)) {
        try ledger.apply(repayment(origin.loanID, accountID: account, principal: money(5), interest: money(1)),
                         id: id, effectiveAt: instant(20))
    }
    #expect(ledger.entries == journal)
    #expect(ledger.debtPosition(for: origin.loanID)?.outstandingPrincipal == money(5))
    #expect(try ledger.balance(for: account) == money(Int64.max - 5))
    try ledger.apply(repayment(origin.loanID, accountID: account, principal: money(5)), id: id, effectiveAt: instant(20))
    #expect(try ledger.balance(for: account) == money(.max))
}

@Test func correctsRepaymentByReversingExactPrincipalInterestAndFee() throws {
    var ledger = Ledger()
    let account = try open(&ledger, with: money(1_000))
    let origin = try originate(&ledger, accountID: account, direction: .receivable, amount: money(1_000))
    let paidID = UUID()
    let paid = try ledger.apply(
        repayment(origin.loanID, accountID: account, principal: money(400), interest: money(10), fee: money(2)),
        id: paidID, effectiveAt: instant(20)
    )
    let history = ledger.entries
    let replacementID = UUID()
    let id = UUID()
    let invalid = Correction(originalCommandID: paidID, reason: "Incorrect split", attribution: "Owner",
                             effectiveAt: instant(20),
                             replacement: .debt(id: replacementID, command: repayment(origin.loanID, accountID: account,
                                                                                      principal: money(1_001))))
    #expect(throws: LedgerError.debt(.principalOverpayment(origin.loanID))) {
        try ledger.apply(invalid, id: id, recordedAt: instant(50))
    }
    #expect(ledger.entries == history)
    #expect(ledger.debtReceipt(for: replacementID) == nil)
    #expect(ledger.debtPosition(for: origin.loanID)?.outstandingPrincipal == money(600))
    #expect(try ledger.balance(for: account) == money(408))

    let corrected = repayment(origin.loanID, accountID: account, principal: money(350), interest: money(8), fee: money(1))
    let correction = Correction(originalCommandID: paidID, reason: "Incorrect split", attribution: "Owner",
                                effectiveAt: instant(20), replacement: .debt(id: replacementID, command: corrected))
    let receipt = try ledger.apply(correction, id: id, recordedAt: instant(50))
    #expect(receipt.originalEffectiveAt == instant(20))
    #expect(receipt.recordedAt == instant(50))
    #expect(receipt.reversalEntries.map(\.change.minorUnits) == [2, -10, -400])
    #expect(receipt.reversalEntries.map(\.kind) == [.debtFee, .debtInterestReceived, .debtPrincipal])
    #expect(receipt.reversalEntries.allSatisfy { $0.loanID == origin.loanID && $0.reversesCommandID == paidID })
    #expect(ledger.entries.prefix(history.count).elementsEqual(history))
    #expect(ledger.debtReceipt(for: paidID) == paid)
    #expect(ledger.debtReceipt(for: replacementID)?.originationCommandID == origin.commandID)
    #expect(ledger.debtPosition(for: origin.loanID)?.outstandingPrincipal == money(650))
    #expect(try ledger.balance(for: account) == money(357))
    #expect(try ledger.apply(correction, id: id, recordedAt: instant(51)) == receipt)
    #expect(throws: LedgerError.alreadyReversed(paidID)) { try ledger.apply(correction, id: UUID()) }
}

@Test func historicalPrincipalBoundsPreventBackdatedOverpaymentAndInvalidVoid() throws {
    var ledger = Ledger()
    let account = try open(&ledger, with: money(0))
    let origin = try originate(&ledger, accountID: account, direction: .liability, amount: money(100))
    let loanID = origin.loanID
    let request = repayment(loanID, accountID: account, principal: money(100))
    #expect(throws: LedgerError.debt(.repaymentBeforeOrigination(loanID))) {
        try ledger.apply(request, id: UUID(), effectiveAt: instant(9))
    }
    let paidID = UUID()
    try ledger.apply(request, id: paidID, effectiveAt: instant(20))
    let void = Correction(originalCommandID: origin.commandID, reason: "Invalid origination", attribution: "Owner")
    #expect(throws: LedgerError.debt(.activeRepayments(loanID))) {
        try ledger.apply(void, id: UUID(), recordedAt: instant(25))
    }
    let premature = Correction(originalCommandID: paidID, reason: "Returned payment", attribution: "Owner",
                               effectiveAt: instant(19))
    #expect(throws: LedgerError.debt(.correctionBeforeOriginal(loanID))) {
        try ledger.apply(premature, id: UUID(), recordedAt: instant(30))
    }
    try ledger.apply(Correction(originalCommandID: paidID, reason: "Returned payment", attribution: "Owner"),
                     id: UUID(), recordedAt: instant(30))
    let history = ledger.entries
    #expect(throws: LedgerError.debt(.invalidHistoricalPrincipal(loanID))) {
        try ledger.apply(request, id: UUID(), effectiveAt: instant(15), recordedAt: instant(35))
    }
    let historicalVoid = Correction(originalCommandID: origin.commandID, reason: "Invalid origination",
                                    attribution: "Owner", effectiveAt: instant(15))
    #expect(throws: LedgerError.debt(.invalidHistoricalPrincipal(loanID))) {
        try ledger.apply(historicalVoid, id: UUID(), recordedAt: instant(35))
    }
    #expect(ledger.entries == history)
    #expect(ledger.debtPosition(for: loanID)?.outstandingPrincipal == money(100))

    try ledger.apply(void, id: UUID(), recordedAt: instant(35))
    #expect(ledger.debtPosition(for: loanID)?.status == .voided)
    #expect(ledger.debtPosition(for: loanID)?.originalPrincipal == money(100))
    #expect(ledger.debtPosition(for: loanID)?.outstandingPrincipal == money(0))
    #expect(ledger.debtReceipt(for: origin.commandID) == origin)
    #expect(try ledger.balance(for: account) == money(0))
    #expect(throws: LedgerError.debt(.voidedLoan(loanID))) {
        try ledger.apply(request, id: UUID(), effectiveAt: instant(40))
    }
}
