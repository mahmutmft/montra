import struct Foundation.Date
import struct Foundation.UUID
import MontraDomain
import Testing

private let effectiveAt = Date(timeIntervalSinceReferenceDate: 100)
private let capturedAt = Date(timeIntervalSinceReferenceDate: 200)

private struct TransferFixture {
    let sourceID = UUID()
    let destinationID = UUID()
    var ledger = Ledger()

    init(source: Currency = .eur, destination: Currency = .mkd, startingSource: Int64 = 20_000,
         startingDestination: Int64 = 0) throws {
        try ledger.apply(
            .open(Account(id: sourceID, name: "Source", currency: source),
                  openingBalance: Money(minorUnits: startingSource, currency: source)),
            id: UUID()
        )
        try ledger.apply(
            .open(Account(id: destinationID, name: "Destination", currency: destination),
                  openingBalance: Money(minorUnits: startingDestination, currency: destination)),
            id: UUID()
        )
    }

    func request(sent: Money = Money(minorUnits: 10_000, currency: .eur),
                 received: Money = Money(minorUnits: 610_000, currency: .mkd),
                 quote: ExchangeQuote? = nil, fee: TransferFee? = nil, reason: String? = nil) -> Transfer {
        Transfer(sourceAccountID: sourceID, destinationAccountID: destinationID, sent: sent,
                 received: received, quote: quote, fee: fee, discrepancyReason: reason)
    }
}

private func quote(_ rate: String, source: Currency = .eur, destination: Currency = .mkd,
                   provenance: String = "Statement FX confirmation") throws -> ExchangeQuote {
    try ExchangeQuote(sourceCurrency: source, destinationCurrency: destination, rate: rate,
                      provenance: provenance, effectiveAt: effectiveAt, capturedAt: capturedAt)
}

@Test func sameCurrencyTransferMovesPrincipalWithoutIncomeOrExpense() throws {
    var fixture = try TransferFixture(source: .mkd, startingSource: 1_000_000, startingDestination: 100_000)
    let amount = Money(minorUnits: 300_000, currency: .mkd)
    let request = fixture.request(sent: amount, received: amount)
    let id = UUID()
    let receipt = try fixture.ledger.apply(request, id: id)
    #expect(receipt.quotedReceived == nil)
    #expect(receipt.entries.map(\.kind) == [.transferOut, .transferIn])
    #expect(receipt.entries.allSatisfy { !$0.kind.isOrdinaryExpense && $0.commandID == id })
    #expect(try fixture.ledger.balance(for: fixture.sourceID).minorUnits == 700_000)
    #expect(try fixture.ledger.balance(for: fixture.destinationID).minorUnits == 400_000)
}

@Test(arguments: [TransferFee.Side.source, .destination])
func explicitFeeIsIndependentOfPrincipalAndQuote(_ side: TransferFee.Side) throws {
    var fixture = try TransferFixture()
    let fx = try quote("61.0000")
    let fee = TransferFee(side: side, amount: Money(minorUnits: 1_000, currency: side == .source ? .eur : .mkd))
    let request = fixture.request(quote: fx, fee: fee)
    let id = UUID()
    let receipt = try fixture.ledger.apply(request, id: id)
    #expect(receipt.transfer.quote?.rate == "61.0000")
    #expect(receipt.transfer.quote?.provenance == fx.provenance)
    #expect(receipt.transfer.quote?.effectiveAt == effectiveAt)
    #expect(receipt.transfer.quote?.capturedAt == capturedAt)
    #expect(receipt.entries.map(\.kind) == [.transferOut, .transferIn, .transferFee])
    #expect(receipt.entries.filter { $0.kind.isOrdinaryExpense }.map(\.change.minorUnits) == [-1_000])
    #expect(try fixture.ledger.balance(for: fixture.sourceID).minorUnits == (side == .source ? 9_000 : 10_000))
    #expect(try fixture.ledger.balance(for: fixture.destinationID).minorUnits == (side == .source ? 610_000 : 609_000))
    #expect(try fixture.ledger.apply(request, id: id) == receipt)
    #expect(fixture.ledger.transferReceipt(for: id) == receipt)
    #expect(fixture.ledger.entries.count == 5)
}

@Test func quoteRoundingComparesWithoutChangingActualsOrInventingACharge() throws {
    var fixture = try TransferFixture(source: .usd, destination: .rsd)
    let sent = Money(minorUnits: 1, currency: .usd)
    let withinTolerance = Money(minorUnits: 1, currency: .rsd)
    let fx = try quote("1.5", source: .usd, destination: .rsd)
    let inTolerance = try fixture.ledger.apply(fixture.request(sent: sent, received: withinTolerance, quote: fx), id: UUID())
    #expect(inTolerance.quotedReceived?.minorUnits == 2)
    #expect(inTolerance.entries.last?.change == withinTolerance)

    let actual = Money(minorUnits: 4, currency: .rsd)
    let beyondTolerance = fixture.request(sent: sent, received: actual, quote: fx)
    let before = fixture.ledger.entries
    let id = UUID()
    #expect(throws: LedgerError.unexplainedExchangeDiscrepancy) { try fixture.ledger.apply(beyondTolerance, id: id) }
    let blank = fixture.request(sent: sent, received: actual, quote: fx, reason: " \n ")
    #expect(throws: LedgerError.unexplainedExchangeDiscrepancy) { try fixture.ledger.apply(blank, id: id) }
    #expect(fixture.ledger.entries == before)
    #expect(fixture.ledger.transferReceipt(for: id) == nil)
    #expect(try fixture.ledger.balance(for: fixture.sourceID).minorUnits == 19_999)
    #expect(try fixture.ledger.balance(for: fixture.destinationID).minorUnits == 1)

    let explained = fixture.request(sent: sent, received: actual, quote: fx, reason: "Bank settled at a different rate")
    let receipt = try fixture.ledger.apply(explained, id: id)
    #expect(receipt.transfer.discrepancyReason == explained.discrepancyReason)
    #expect(receipt.quotedReceived?.minorUnits == 2)
    #expect(receipt.entries.map(\.kind) == [.transferOut, .transferIn])
    #expect(try fixture.ledger.balance(for: fixture.destinationID).minorUnits == 5)
}

@Test func commandIdentityIsSharedWithOrdinaryPostings() throws {
    var fixture = try TransferFixture()
    let id = UUID()
    let request = fixture.request(quote: try quote("61"))
    let receipt = try fixture.ledger.apply(request, id: id)
    let another = try fixture.ledger.apply(request, id: UUID())
    let before = fixture.ledger.entries
    #expect(another.commandID != receipt.commandID)
    #expect(try fixture.ledger.apply(request, id: id) == receipt)
    let changed = fixture.request(quote: try quote("61", provenance: "Different confirmation"))
    #expect(throws: LedgerError.commandConflict(id)) { try fixture.ledger.apply(changed, id: id) }
    #expect(throws: LedgerError.commandConflict(id)) {
        try fixture.ledger.apply(.income(accountID: fixture.sourceID, amount: request.sent), id: id)
    }
    let postingID = UUID()
    try fixture.ledger.apply(.income(accountID: fixture.sourceID, amount: request.sent), id: postingID)
    #expect(throws: LedgerError.commandConflict(postingID)) { try fixture.ledger.apply(request, id: postingID) }
    #expect(fixture.ledger.entries.dropLast().elementsEqual(before))
}

@Test func invalidInputsAndLateArithmeticFailuresLeaveNoPartialTransfer() throws {
    var fixture = try TransferFixture(startingSource: .min + 10_001, startingDestination: .max - 610_000)
    let fx = try quote("61")
    let before = fixture.ledger.entries
    let id = UUID()
    let request = fixture.request(quote: fx)
    let failures: [(Transfer, LedgerError)] = [
        (fixture.request(), .missingExchangeQuote),
        (fixture.request(quote: try quote("61", source: .usd)), .exchangeQuoteCurrencyMismatch),
        (fixture.request(sent: Money(minorUnits: 0, currency: .eur), quote: fx), .nonPositiveAmount),
        (fixture.request(sent: Money(minorUnits: 10_000, currency: .usd), quote: fx),
         .money(.currencyMismatch(expected: .eur, actual: .usd))),
        (fixture.request(received: Money(minorUnits: 610_001, currency: .mkd), quote: fx), .money(.overflow)),
        (fixture.request(quote: fx, fee: TransferFee(side: .source, amount: Money(minorUnits: 2, currency: .eur))),
         .money(.overflow)),
        (fixture.request(quote: fx, fee: TransferFee(side: .destination, amount: Money(minorUnits: 1, currency: .rsd))),
         .money(.currencyMismatch(expected: .mkd, actual: .rsd))),
    ]
    for (invalid, error) in failures {
        #expect(throws: error) { try fixture.ledger.apply(invalid, id: id) }
        #expect(fixture.ledger.entries == before)
        #expect(fixture.ledger.transferReceipt(for: id) == nil)
        #expect(try fixture.ledger.balance(for: fixture.sourceID).minorUnits == Int64.min + 10_001)
        #expect(try fixture.ledger.balance(for: fixture.destinationID).minorUnits == Int64.max - 610_000)
    }
    try fixture.ledger.apply(request, id: id)
    #expect(try fixture.ledger.balance(for: fixture.sourceID).minorUnits == Int64.min + 1)
    #expect(try fixture.ledger.balance(for: fixture.destinationID).minorUnits == Int64.max)
}

@Test func sameCurrencyRequiresEqualAmountsAndDistinctKnownAccounts() throws {
    var fixture = try TransferFixture(source: .mkd)
    let sent = Money(minorUnits: 100, currency: .mkd)
    let received = Money(minorUnits: 101, currency: .mkd)
    let missing = UUID()
    let before = fixture.ledger.entries
    #expect(throws: LedgerError.unequalTransferAmounts) {
        try fixture.ledger.apply(fixture.request(sent: sent, received: received), id: UUID())
    }
    #expect(throws: LedgerError.sameTransferAccount) {
        try fixture.ledger.apply(Transfer(sourceAccountID: fixture.sourceID, destinationAccountID: fixture.sourceID,
                                          sent: sent, received: sent), id: UUID())
    }
    #expect(throws: LedgerError.unknownAccount(missing)) {
        try fixture.ledger.apply(Transfer(sourceAccountID: fixture.sourceID, destinationAccountID: missing,
                                          sent: sent, received: sent), id: UUID())
    }
    let fx = try quote("1", source: .mkd)
    #expect(throws: LedgerError.unexpectedExchangeQuote) {
        try fixture.ledger.apply(fixture.request(sent: sent, received: sent, quote: fx), id: UUID())
    }
    #expect(fixture.ledger.entries == before)
}

@Test(arguments: ["0", "0.0", "-61", "1e2", "1,2", "1..1", "1.", " 61", "١"])
func rejectsInvalidQuotes(rate: String) {
    #expect(throws: ExchangeRateError.invalidRate) { try quote(rate) }
}

@Test func quotePrecisionProvenanceAndOverflowAreChecked() throws {
    #expect(throws: ExchangeRateError.unsupportedPrecision) { try quote("0.0000000000000000001") }
    #expect(throws: ExchangeRateError.unsupportedPrecision) { try quote("1234567890123456789") }
    #expect(throws: ExchangeRateError.invalidProvenance) { try quote("61", provenance: "  ") }

    var fixture = try TransferFixture(startingSource: .max)
    let sent = Money(minorUnits: .max, currency: .eur)
    let received = Money(minorUnits: .max, currency: .mkd)
    let wideRate = try quote("0.999999999999999999")
    let accepted = fixture.request(sent: sent, received: received, quote: wideRate, reason: "Observed amount")
    let overflow = fixture.request(sent: sent, received: received, quote: try quote("2"), reason: "Observed amount")
    let id = UUID()
    #expect(throws: LedgerError.money(.overflow)) { try fixture.ledger.apply(overflow, id: id) }
    let receipt = try fixture.ledger.apply(accepted, id: id)
    #expect(receipt.quotedReceived?.minorUnits == Int64.max - 9)
    #expect(try fixture.ledger.balance(for: fixture.destinationID) == received)
}
