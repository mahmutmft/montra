import struct Foundation.Date
import struct Foundation.UUID
import MontraDomain
import Testing

private let originalDate = Date(timeIntervalSinceReferenceDate: 100)
private let originalAuditTime = Date(timeIntervalSinceReferenceDate: 110)
private let correctionDate = Date(timeIntervalSinceReferenceDate: 150)
private let auditTime = Date(timeIntervalSinceReferenceDate: 300)

private func amount(_ minorUnits: Int64, _ currency: Currency = .mkd) -> Money {
    Money(minorUnits: minorUnits, currency: currency)
}

private func open(_ ledger: inout Ledger, with balance: Money = amount(100_000)) throws -> UUID {
    let account = Account(id: UUID(), name: "Test Account", currency: balance.currency)
    try ledger.apply(.open(account, openingBalance: balance), id: UUID(),
                     effectiveAt: originalDate, recordedAt: originalAuditTime)
    return account.id
}

@Test func correctsExpenseWithLinkedReplacementAndPreservesOriginal() throws {
    var ledger = Ledger()
    let account = try open(&ledger)
    let originalID = UUID()
    let original = try ledger.apply(.expense(accountID: account, amount: amount(12_550)),
                                    id: originalID, effectiveAt: originalDate, recordedAt: originalAuditTime)
    let prefix = ledger.entries
    let replacementID = UUID()
    let correction = Correction(originalCommandID: originalID, reason: "Matched statement",
                                attribution: "Owner",
                                replacement: .posting(id: replacementID, command: .expense(accountID: account, amount: amount(12_000))))
    let commandID = UUID()
    let receipt = try ledger.apply(correction, id: commandID, recordedAt: auditTime)

    #expect(ledger.entries.prefix(prefix.count).elementsEqual(prefix))
    #expect(original.effectiveAt == originalDate)
    #expect(original.recordedAt == originalAuditTime)
    #expect(receipt.originalEffectiveAt == originalDate)
    #expect(receipt.effectiveAt == auditTime)
    #expect(receipt.recordedAt == auditTime)
    #expect(receipt.correction.reason == "Matched statement")
    #expect(receipt.correction.attribution == "Owner")
    #expect(receipt.reversalEntries.map(\.reversesCommandID) == [originalID])
    #expect(receipt.reversalEntries.map(\.change.minorUnits) == [12_550])
    #expect(receipt.reversalEntries.map(\.kind) == [.expense])
    #expect(receipt.replacementEntries.map(\.commandID) == [replacementID])
    #expect(receipt.replacementEntries.map(\.effectiveAt) == [auditTime])
    #expect(receipt.replacementEntries.map(\.reversesCommandID) == [nil])
    #expect(try ledger.balance(for: account) == amount(88_000))
    #expect(ledger.correctionReceipt(for: commandID) == receipt)

    let second = try ledger.apply(
        Correction(originalCommandID: replacementID, reason: "Duplicate receipt", attribution: "Owner"),
        id: UUID(), recordedAt: auditTime
    )
    #expect(second.reversalEntries.map(\.reversesCommandID) == [replacementID])
    #expect(try ledger.balance(for: account) == amount(100_000))
}

@Test func backdatedCorrectionSignalsAffectedAccountsAndInclusiveCutoff() throws {
    var ledger = Ledger()
    let from = try open(&ledger)
    let to = try open(&ledger)
    let originalID = UUID()
    try ledger.apply(.income(accountID: from, amount: amount(90)), id: originalID,
                     effectiveAt: originalDate, recordedAt: originalAuditTime)
    let request = Correction(originalCommandID: originalID, reason: "Wrong account", attribution: "Owner",
                             effectiveAt: correctionDate,
                             replacement: .posting(id: UUID(), command: .income(accountID: to, amount: amount(90))))
    let result = try ledger.apply(request, id: UUID(), recordedAt: auditTime)
    #expect(result.originalEffectiveAt == originalDate)
    #expect(result.reversalEntries.map(\.effectiveAt) == [correctionDate])
    #expect(result.replacementEntries.map(\.recordedAt) == [auditTime])
    #expect(result.affects(accountID: from, through: correctionDate))
    #expect(result.affects(accountID: to, through: auditTime))
    #expect(!result.affects(accountID: from, through: originalDate))
    #expect(!result.affects(accountID: UUID(), through: auditTime))
    #expect(try ledger.balance(for: from) == amount(100_000))
    #expect(try ledger.balance(for: to) == amount(100_090))
}

@Test func reversesExactFXAndFeeWithoutRequoting() throws {
    var ledger = Ledger()
    let source = try open(&ledger, with: amount(20_000, .eur))
    let destination = try open(&ledger, with: amount(0))
    let quote = try ExchangeQuote(sourceCurrency: .eur, destinationCurrency: .mkd, rate: "61",
                                  provenance: "Statement", effectiveAt: originalDate, capturedAt: originalAuditTime)
    let originalID = UUID()
    let transfer = Transfer(sourceAccountID: source, destinationAccountID: destination, sent: amount(10_000, .eur),
                            received: amount(610_000), quote: quote,
                            fee: TransferFee(side: .destination, amount: amount(1_000)))
    let original = try ledger.apply(transfer, id: originalID, effectiveAt: originalDate, recordedAt: originalAuditTime)
    let receipt = try ledger.apply(
        Correction(originalCommandID: originalID, reason: "Duplicated transfer", attribution: "Owner"),
        id: UUID(), recordedAt: auditTime
    )
    #expect(receipt.reversalEntries.map(\.kind) == [.transferFee, .transferIn, .transferOut])
    #expect(receipt.reversalEntries.map(\.change) == [amount(1_000), amount(-610_000), amount(10_000, .eur)])
    #expect(receipt.reversalEntries.allSatisfy { $0.reversesCommandID == originalID })
    #expect(receipt.replacementEntries.isEmpty)
    #expect(ledger.transferReceipt(for: originalID) == original)
    #expect(try ledger.balance(for: source) == amount(20_000, .eur))
    #expect(try ledger.balance(for: destination) == amount(0))
}

@Test func reversalAndReplacementAreAtomicWhenAnyLegFails() throws {
    var ledger = Ledger()
    let source = try open(&ledger, with: amount(100))
    let destination = try open(&ledger, with: amount(300))
    let originalID = UUID()
    let valid = Transfer(sourceAccountID: source, destinationAccountID: destination,
                         sent: amount(50), received: amount(50))
    try ledger.apply(valid, id: originalID, effectiveAt: originalDate)
    let prefix = ledger.entries
    let replacementID = UUID()
    let invalid = Transfer(sourceAccountID: source, destinationAccountID: destination,
                           sent: amount(120), received: amount(110))
    let requestID = UUID()
    let replacement = Correction(originalCommandID: originalID, reason: "Fix", attribution: "Owner",
                                 replacement: .transfer(id: replacementID, transfer: invalid))
    #expect(throws: LedgerError.unequalTransferAmounts) { try ledger.apply(replacement, id: requestID) }
    #expect(ledger.entries == prefix)
    #expect(ledger.correctionReceipt(for: requestID) == nil)
    #expect(ledger.transferReceipt(for: replacementID) == nil)
    #expect(try ledger.balance(for: source) == amount(50))
    #expect(try ledger.balance(for: destination) == amount(350))

    let validReplacement = Correction(originalCommandID: originalID, reason: "Fix", attribution: "Owner",
                                       replacement: .transfer(id: replacementID, transfer: valid))
    let corrected = try ledger.apply(validReplacement, id: requestID)
    #expect(corrected.reversalEntries.count == 2)
    #expect(corrected.replacementEntries.count == 2)
    #expect(try ledger.balance(for: source) == amount(50))
    #expect(try ledger.balance(for: destination) == amount(350))
}

@Test func reversalOverflowCannotPublishEarlierLegs() throws {
    var ledger = Ledger()
    let source = try open(&ledger, with: amount(.max))
    let destination = try open(&ledger, with: amount(0))
    let originalID = UUID()
    try ledger.apply(Transfer(sourceAccountID: source, destinationAccountID: destination,
                              sent: amount(1), received: amount(1)), id: originalID)
    try ledger.apply(.income(accountID: source, amount: amount(1)), id: UUID())
    let prefix = ledger.entries
    let correction = Correction(originalCommandID: originalID, reason: "Reverse", attribution: "Owner")
    let id = UUID()
    #expect(throws: LedgerError.money(.overflow)) { try ledger.apply(correction, id: id) }
    #expect(ledger.entries == prefix)
    #expect(ledger.correctionReceipt(for: id) == nil)
    #expect(try ledger.balance(for: destination) == amount(1))
    #expect(try ledger.balance(for: source) == amount(.max))
}

@Test func correctionReplayPreservesAuditTimeAndRejectsChangedPayloads() throws {
    var ledger = Ledger()
    let account = try open(&ledger)
    let originalID = UUID()
    try ledger.apply(.expense(accountID: account, amount: amount(50)), id: originalID, effectiveAt: originalDate)
    let id = UUID()
    let request = Correction(originalCommandID: originalID, reason: "Reverse", attribution: "Owner")
    let first = try ledger.apply(request, id: id, recordedAt: auditTime)
    let replay = try ledger.apply(request, id: id, recordedAt: auditTime.addingTimeInterval(40))
    #expect(replay == first)
    for changed in [
        Correction(originalCommandID: originalID, reason: "Changed", attribution: "Owner"),
        Correction(originalCommandID: originalID, reason: "Reverse", attribution: "Owner", effectiveAt: correctionDate),
        Correction(originalCommandID: originalID, reason: "Reverse", attribution: "Owner",
                   replacement: .posting(id: UUID(), command: .expense(accountID: account, amount: amount(10)))),
    ] {
        #expect(throws: LedgerError.commandConflict(id)) { try ledger.apply(changed, id: id) }
    }
    #expect(throws: LedgerError.alreadyReversed(originalID)) { try ledger.apply(request, id: UUID()) }
    #expect(throws: LedgerError.commandConflict(id)) {
        try ledger.apply(.income(accountID: account, amount: amount(1)), id: id)
    }
    #expect(ledger.entries.count == 3)
}

@Test func correctionRejectsUnsupportedTargetsAndReusedReplacementIDs() throws {
    var ledger = Ledger()
    let account = try open(&ledger)
    let originalID = UUID()
    let opening = try #require(ledger.entries.first)
    try ledger.apply(.income(accountID: account, amount: amount(50)), id: originalID)
    let prefix = ledger.entries
    let id = UUID()
    let missing = UUID()
    #expect(throws: LedgerError.unsupportedCorrectionTarget(opening.commandID)) {
        try ledger.apply(Correction(originalCommandID: opening.commandID, reason: "Fix", attribution: "Owner"), id: id)
    }
    #expect(throws: LedgerError.unknownOperation(missing)) {
        try ledger.apply(Correction(originalCommandID: missing, reason: "Fix", attribution: "Owner"), id: id)
    }
    for taken in [id, originalID, opening.commandID] {
        let correction = Correction(originalCommandID: originalID, reason: "Fix", attribution: "Owner",
                                    replacement: .posting(id: taken, command: .income(accountID: account, amount: amount(10))))
        #expect(throws: LedgerError.commandConflict(taken)) { try ledger.apply(correction, id: id) }
    }
    #expect(throws: LedgerError.missingCorrectionReason) {
        try ledger.apply(Correction(originalCommandID: originalID, reason: " ", attribution: "Owner"), id: id)
    }
    #expect(throws: LedgerError.missingCorrectionAttribution) {
        try ledger.apply(Correction(originalCommandID: originalID, reason: "Fix", attribution: ""), id: id)
    }
    #expect(ledger.entries == prefix)
    #expect(try ledger.balance(for: account) == amount(100_050))
}
