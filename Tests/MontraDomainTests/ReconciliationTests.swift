import struct Foundation.Date
import struct Foundation.UUID
import MontraDomain
import Testing

private func date(_ seconds: Double) -> Date {
    Date(timeIntervalSinceReferenceDate: seconds)
}

private func money(_ minorUnits: Int64, _ currency: Currency = .mkd) -> Money {
    Money(minorUnits: minorUnits, currency: currency)
}

private func open(_ ledger: inout Ledger, balance: Money) throws -> UUID {
    let account = Account(id: UUID(), name: "Statement account", currency: balance.currency)
    try ledger.apply(.open(account, openingBalance: balance), id: UUID(), effectiveAt: date(10))
    return account.id
}

private func statement(_ account: UUID, _ balance: Money, cutoff: Date = date(100),
                       provenance: String = "Statement 1") -> StatementComparison {
    StatementComparison(accountID: account, cutoff: cutoff, statementBalance: balance, provenance: provenance)
}

@Test func comparesNativeBalanceAtInclusiveCutoffWithoutPosting() throws {
    var ledger = Ledger()
    let account = try open(&ledger, balance: money(950, .eur))
    let other = try open(&ledger, balance: money(10_000, .eur))
    try ledger.apply(.income(accountID: account, amount: money(50, .eur)), id: UUID(), effectiveAt: date(100))
    try ledger.apply(.expense(accountID: account, amount: money(25, .eur)), id: UUID(), effectiveAt: date(101))
    try ledger.apply(.income(accountID: other, amount: money(500, .eur)), id: UUID(), effectiveAt: date(100))
    let journal = ledger.entries
    let id = UUID()
    let comparison = statement(account, money(1_000, .eur))

    let checkpoint = try ledger.reconcile(comparison, id: id, recordedAt: date(200))
    #expect(checkpoint.ledgerBalance == money(1_000, .eur))
    #expect(checkpoint.discrepancy == money(0, .eur))
    #expect(checkpoint.comparison == comparison)
    #expect(checkpoint.recordedAt == date(200))
    #expect(ledger.reconciliationCheckpoint(for: id) == checkpoint)
    #expect(ledger.reconciliationStatus(for: id) == .matched)
    #expect(ledger.entries == journal)
    #expect(try ledger.balance(for: account) == money(975, .eur))
}

@Test(arguments: [10, -10] as [Int64])
func recordsSignedDiscrepanciesWithoutBalancingTransactions(_ difference: Int64) throws {
    var ledger = Ledger()
    let account = try open(&ledger, balance: money(990))
    let journal = ledger.entries
    let id = UUID()
    let checkpoint = try ledger.reconcile(statement(account, money(990 + difference)), id: id)
    #expect(checkpoint.discrepancy == money(difference))
    #expect(ledger.reconciliationStatus(for: id) == .discrepancy)
    #expect(ledger.entries == journal)
    #expect(try ledger.balance(for: account) == money(990))
}

@Test func includesEveryTransferLegAndExplicitFeeAtCutoff() throws {
    var ledger = Ledger()
    let source = try open(&ledger, balance: money(20_000, .eur))
    let destination = try open(&ledger, balance: money(0))
    let quote = try ExchangeQuote(sourceCurrency: .eur, destinationCurrency: .mkd, rate: "61",
                                  provenance: "Statement FX", effectiveAt: date(100), capturedAt: date(110))
    try ledger.apply(
        Transfer(sourceAccountID: source, destinationAccountID: destination,
                 sent: money(10_000, .eur), received: money(610_000), quote: quote,
                 fee: TransferFee(side: .destination, amount: money(1_000))),
        id: UUID(), effectiveAt: date(100)
    )

    let debited = try ledger.reconcile(statement(source, money(10_000, .eur)), id: UUID())
    let credited = try ledger.reconcile(statement(destination, money(609_000)), id: UUID())
    #expect(debited.discrepancy == money(0, .eur))
    #expect(credited.discrepancy == money(0))
}

@Test func backdatedCorrectionFlagsCoveredAccountsWithoutRewritingCheckpoints() throws {
    var ledger = Ledger()
    let source = try open(&ledger, balance: money(1_000))
    let destination = try open(&ledger, balance: money(0))
    let original = UUID()
    try ledger.apply(.income(accountID: source, amount: money(200)), id: original, effectiveAt: date(50))
    let earlyID = UUID()
    let sourceCheckpointID = UUID()
    let destinationCheckpointID = UUID()
    let comparison = statement(source, money(1_200))
    let prior = try ledger.reconcile(comparison, id: sourceCheckpointID, recordedAt: date(200))
    try ledger.reconcile(statement(source, money(1_200), cutoff: date(89)), id: earlyID)
    try ledger.reconcile(statement(destination, money(0)), id: destinationCheckpointID)

    try ledger.apply(.expense(accountID: source, amount: money(10)), id: UUID(), effectiveAt: date(101))
    #expect(ledger.reconciliationStatus(for: sourceCheckpointID) == .matched)
    try ledger.apply(
        Correction(originalCommandID: original, reason: "Wrong receiving account", attribution: "Owner",
                   effectiveAt: date(90), replacement: .posting(id: UUID(), command: .income(accountID: destination, amount: money(200)))),
        id: UUID(), recordedAt: date(250)
    )
    #expect(ledger.reconciliationStatus(for: earlyID) == .matched)
    #expect(ledger.reconciliationStatus(for: sourceCheckpointID) == .needsReview)
    #expect(ledger.reconciliationStatus(for: destinationCheckpointID) == .needsReview)
    #expect(ledger.reconciliationCheckpoint(for: sourceCheckpointID) == prior)
    #expect(try ledger.reconcile(comparison, id: sourceCheckpointID, recordedAt: date(300)) == prior)
    #expect(ledger.reconciliationStatus(for: sourceCheckpointID) == .needsReview)

    let rechecked = try ledger.reconcile(comparison, id: UUID())
    #expect(rechecked.ledgerBalance == money(1_000))
    #expect(rechecked.discrepancy == money(200))
    #expect(ledger.reconciliationStatus(for: rechecked.commandID) == .discrepancy)
}

@Test func laterImportedActivityAtCutoffFlagsOnlyItsOwnAccount() throws {
    var ledger = Ledger()
    let first = try open(&ledger, balance: money(90))
    let second = try open(&ledger, balance: money(30))
    let checkpoint = try ledger.reconcile(statement(first, money(100)), id: UUID())
    let other = try ledger.reconcile(statement(second, money(30)), id: UUID())
    #expect(ledger.reconciliationStatus(for: checkpoint.commandID) == .discrepancy)
    try ledger.apply(.income(accountID: first, amount: money(10)), id: UUID(),
                     effectiveAt: date(100), recordedAt: date(250))

    #expect(ledger.reconciliationStatus(for: checkpoint.commandID) == .needsReview)
    #expect(ledger.reconciliationStatus(for: other.commandID) == .matched)
    #expect(ledger.reconciliationCheckpoint(for: checkpoint.commandID)?.discrepancy == money(10))
    let fresh = try ledger.reconcile(statement(first, money(100)), id: UUID())
    #expect(ledger.reconciliationStatus(for: fresh.commandID) == .matched)
}

@Test func rejectsInvalidComparisonsAndSharesCommandIDsWithPostings() throws {
    var ledger = Ledger()
    let account = try open(&ledger, balance: money(10))
    let id = UUID()
    let missing = UUID()
    let journal = ledger.entries
    #expect(throws: LedgerError.unknownAccount(missing)) {
        try ledger.reconcile(statement(missing, money(10)), id: id)
    }
    #expect(throws: LedgerError.money(.currencyMismatch(expected: .mkd, actual: .rsd))) {
        try ledger.reconcile(statement(account, money(10, .rsd)), id: id)
    }
    #expect(throws: LedgerError.missingStatementProvenance) {
        try ledger.reconcile(statement(account, money(10), provenance: " \n "), id: id)
    }
    #expect(throws: LedgerError.invalidEntryDate) {
        try ledger.reconcile(statement(account, money(10), cutoff: date(.infinity)), id: id)
    }
    #expect(ledger.entries == journal)
    #expect(ledger.reconciliationStatus(for: id) == nil)
    let valid = statement(account, money(10))
    let original = try ledger.reconcile(valid, id: id)
    #expect(try ledger.reconcile(valid, id: id, recordedAt: date(250)) == original)
    for changed in [
        statement(account, money(11)),
        statement(account, money(10), cutoff: date(99)),
        statement(account, money(10), provenance: "Other statement"),
    ] {
        #expect(throws: LedgerError.commandConflict(id)) { try ledger.reconcile(changed, id: id) }
    }
    #expect(throws: LedgerError.commandConflict(id)) {
        try ledger.apply(.income(accountID: account, amount: money(1)), id: id)
    }
    let posting = try #require(journal.first)
    #expect(throws: LedgerError.commandConflict(posting.commandID)) {
        try ledger.reconcile(valid, id: posting.commandID)
    }
}

@Test func sumsAsOfBalancesExactlyWhenIntermediateValuesExceedInt64() throws {
    var ledger = Ledger()
    let positive = try open(&ledger, balance: money(.max))
    let negative = try open(&ledger, balance: money(.min))

    try ledger.apply(.expense(accountID: positive, amount: money(.max)), id: UUID(), effectiveAt: date(120))
    try ledger.apply(.income(accountID: positive, amount: money(.max)), id: UUID(), effectiveAt: date(70))
    try ledger.apply(.expense(accountID: positive, amount: money(.max)), id: UUID(), effectiveAt: date(80))

    try ledger.apply(.income(accountID: negative, amount: money(.max)), id: UUID(), effectiveAt: date(120))
    try ledger.apply(.expense(accountID: negative, amount: money(.max)), id: UUID(), effectiveAt: date(70))
    try ledger.apply(.income(accountID: negative, amount: money(.max)), id: UUID(), effectiveAt: date(80))

    #expect(try ledger.reconcile(statement(positive, money(.max)), id: UUID()).ledgerBalance == money(.max))
    #expect(try ledger.reconcile(statement(negative, money(.min)), id: UUID()).ledgerBalance == money(.min))
    let failed = UUID()
    #expect(throws: LedgerError.money(.overflow)) {
        try ledger.reconcile(statement(positive, money(0), cutoff: date(70)), id: failed)
    }
    #expect(throws: LedgerError.money(.overflow)) {
        try ledger.reconcile(statement(negative, money(.max)), id: failed)
    }
    #expect(ledger.reconciliationCheckpoint(for: failed) == nil)
    #expect(try ledger.reconcile(statement(negative, money(.min)), id: failed).discrepancy == money(0))
}
