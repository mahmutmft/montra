import struct Foundation.Date
import struct Foundation.UUID

public struct Account: Equatable, Sendable {
    public let id: UUID
    public let name: String
    public let currency: Currency

    public init(id: UUID, name: String, currency: Currency) {
        self.id = id
        self.name = name
        self.currency = currency
    }
}

public enum LedgerCommand: Equatable, Sendable {
    case open(Account, openingBalance: Money)
    case income(accountID: UUID, amount: Money)
    case expense(accountID: UUID, amount: Money)
}

public struct LedgerEntry: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case openingBalance
        case income
        case expense
        case transferOut
        case transferIn
        case transferFee

        public var isOrdinaryExpense: Bool {
            self == .expense || self == .transferFee
        }
    }

    public let commandID: UUID
    public let accountID: UUID
    public let kind: Kind

    /// The signed change in the account's native currency.
    public let change: Money
    public let effectiveAt: Date
    public let recordedAt: Date
    public let reversesCommandID: UUID?

    fileprivate init(
        commandID: UUID, accountID: UUID, kind: Kind, change: Money,
        dates: EntryDates, reversesCommandID: UUID? = nil
    ) {
        self.commandID = commandID
        self.accountID = accountID
        self.kind = kind
        self.change = change
        self.effectiveAt = dates.effective
        self.recordedAt = dates.recorded
        self.reversesCommandID = reversesCommandID
    }
}

fileprivate struct EntryDates {
    let effective: Date
    let recorded: Date

    init(effective: Date?, recorded: Date) throws(LedgerError) {
        let effective = effective ?? recorded
        guard effective.timeIntervalSinceReferenceDate.isFinite,
              recorded.timeIntervalSinceReferenceDate.isFinite else { throw .invalidEntryDate }
        self.effective = effective
        self.recorded = recorded
    }
}

public enum LedgerError: Error, Equatable, Sendable {
    case duplicateAccount(UUID)
    case unknownAccount(UUID)
    case nonPositiveAmount
    case commandConflict(UUID)
    case sameTransferAccount
    case unequalTransferAmounts
    case unexpectedExchangeQuote
    case missingExchangeQuote
    case exchangeQuoteCurrencyMismatch
    case unexplainedExchangeDiscrepancy
    case invalidEntryDate
    case unknownOperation(UUID)
    case unsupportedCorrectionTarget(UUID)
    case alreadyReversed(UUID)
    case missingCorrectionReason
    case missingCorrectionAttribution
    case missingStatementProvenance
    case money(MoneyError)
}

/// A value-type journal. The application must serialize commands against the same
/// ledger and commit them durably when it adds a persistence adapter.
public struct Ledger: Sendable {
    public private(set) var accounts: [UUID: Account] = [:]
    public private(set) var entries: [LedgerEntry] = []

    private var balances: [UUID: Money] = [:]
    private enum AppliedOperation: Sendable {
        case posting(LedgerCommand, effectiveAt: Date?, entry: LedgerEntry)
        case transfer(TransferReceipt, effectiveAt: Date?)
        case correction(CorrectionReceipt)
        case reconciliation(ReconciliationCheckpoint, entryCount: Int)
    }

    private var applied: [UUID: AppliedOperation] = [:]
    private var reversedOperations: Set<UUID> = []

    public init() {}

    public func balance(for accountID: UUID) throws(LedgerError) -> Money {
        guard let balance = balances[accountID] else { throw .unknownAccount(accountID) }
        return balance
    }

    /// Retrying an identical successful command returns its original entry.
    /// Validation finishes before the ledger changes.
    @discardableResult
    public mutating func apply(
        _ command: LedgerCommand, id: UUID, effectiveAt: Date? = nil, recordedAt: Date = Date()
    ) throws(LedgerError) -> LedgerEntry {
        if let previous = applied[id] {
            guard case let .posting(original, originalDate, entry) = previous,
                  original == command, originalDate == effectiveAt else {
                throw .commandConflict(id)
            }
            return entry
        }

        let dates = try EntryDates(effective: effectiveAt, recorded: recordedAt)
        let entry: LedgerEntry
        let newBalance: Money
        switch command {
        case let .open(account, openingBalance):
            guard accounts[account.id] == nil else { throw .duplicateAccount(account.id) }
            guard openingBalance.currency == account.currency else {
                throw .money(.currencyMismatch(expected: account.currency, actual: openingBalance.currency))
            }
            entry = LedgerEntry(commandID: id, accountID: account.id, kind: .openingBalance, change: openingBalance, dates: dates)
            newBalance = openingBalance
        case let .income(accountID, amount):
            (entry, newBalance) = try posting(id: id, accountID: accountID, amount: amount, isExpense: false, dates: dates)
        case let .expense(accountID, amount):
            (entry, newBalance) = try posting(id: id, accountID: accountID, amount: amount, isExpense: true, dates: dates)
        }

        if case let .open(account, _) = command { accounts[account.id] = account }
        balances[entry.accountID] = newBalance
        entries.append(entry)
        applied[id] = .posting(command, effectiveAt: effectiveAt, entry: entry)
        return entry
    }

    private func posting(id: UUID, accountID: UUID, amount: Money, isExpense: Bool, dates: EntryDates)
        throws(LedgerError) -> (LedgerEntry, Money)
    {
        let current = try balance(for: accountID)
        guard amount.minorUnits > 0 else { throw .nonPositiveAmount }

        let change = isExpense ? Money(minorUnits: -amount.minorUnits, currency: amount.currency) : amount
        let updated = try adding(change, to: current)
        let entry = LedgerEntry(commandID: id, accountID: accountID, kind: isExpense ? .expense : .income, change: change, dates: dates)
        return (entry, updated)
    }

    private func adding(_ change: Money, to balance: Money) throws(LedgerError) -> Money {
        do {
            return try balance.adding(change)
        } catch {
            throw .money(error)
        }
    }
}

extension Ledger {
    public func transferReceipt(for commandID: UUID) -> TransferReceipt? {
        guard case let .transfer(receipt, _) = applied[commandID] else { return nil }
        return receipt
    }

    /// Validates all legs and stages their resulting balances before publishing
    /// any changes to the journal or the command ID index.
    @discardableResult
    public mutating func apply(
        _ transfer: Transfer, id: UUID, effectiveAt: Date? = nil, recordedAt: Date = Date()
    ) throws(LedgerError) -> TransferReceipt {
        if let previous = applied[id] {
            guard case let .transfer(receipt, originalDate) = previous,
                  receipt.transfer == transfer, originalDate == effectiveAt else {
                throw .commandConflict(id)
            }
            return receipt
        }

        let dates = try EntryDates(effective: effectiveAt, recorded: recordedAt)
        let sourceID = transfer.sourceAccountID
        let destinationID = transfer.destinationAccountID
        guard sourceID != destinationID else { throw .sameTransferAccount }
        var sourceBalance = try balance(for: sourceID)
        var destinationBalance = try balance(for: destinationID)
        guard transfer.sent.minorUnits > 0, transfer.received.minorUnits > 0 else {
            throw .nonPositiveAmount
        }

        let debit = Money(minorUnits: -transfer.sent.minorUnits, currency: transfer.sent.currency)
        var legs = [
            LedgerEntry(commandID: id, accountID: sourceID, kind: .transferOut, change: debit, dates: dates),
            LedgerEntry(commandID: id, accountID: destinationID, kind: .transferIn, change: transfer.received, dates: dates),
        ]
        sourceBalance = try adding(debit, to: sourceBalance)
        destinationBalance = try adding(transfer.received, to: destinationBalance)
        if let fee = transfer.fee {
            guard fee.amount.minorUnits > 0 else { throw .nonPositiveAmount }
            let change = Money(minorUnits: -fee.amount.minorUnits, currency: fee.amount.currency)
            let feeAccountID: UUID
            switch fee.side {
            case .source:
                sourceBalance = try adding(change, to: sourceBalance)
                feeAccountID = sourceID
            case .destination:
                destinationBalance = try adding(change, to: destinationBalance)
                feeAccountID = destinationID
            }
            legs.append(LedgerEntry(commandID: id, accountID: feeAccountID, kind: .transferFee, change: change, dates: dates))
        }
        let quotedReceived = try compareQuote(for: transfer)
        let receipt = TransferReceipt(commandID: id, transfer: transfer, entries: legs, quotedReceived: quotedReceived)
        balances[sourceID] = sourceBalance
        balances[destinationID] = destinationBalance
        entries.append(contentsOf: legs)
        applied[id] = .transfer(receipt, effectiveAt: effectiveAt)
        return receipt
    }

    private func compareQuote(for transfer: Transfer) throws(LedgerError) -> Money? {
        if transfer.sent.currency == transfer.received.currency {
            guard transfer.quote == nil else { throw .unexpectedExchangeQuote }
            guard transfer.sent == transfer.received else { throw .unequalTransferAmounts }
            return nil
        }
        guard let quote = transfer.quote else { throw .missingExchangeQuote }
        guard quote.sourceCurrency == transfer.sent.currency, quote.destinationCurrency == transfer.received.currency else {
            throw .exchangeQuoteCurrencyMismatch
        }
        let expected: Money
        do {
            expected = try quote.roundedDestination(for: transfer.sent)
        } catch {
            throw .money(error)
        }
        let discrepancy = transfer.received.minorUnits - expected.minorUnits
        if discrepancy.magnitude > 1 {
            guard transfer.discrepancyReason?.hasNonWhitespaceContent == true else {
                throw .unexplainedExchangeDiscrepancy
            }
        }
        return expected
    }
}

extension Ledger {
    public func correctionReceipt(for commandID: UUID) -> CorrectionReceipt? {
        guard case let .correction(receipt) = applied[commandID] else { return nil }
        return receipt
    }

    /// Reverses a posted operation and optionally posts a replacement, as one
    /// mutation. The reversal retains the original classifications and amounts.
    @discardableResult
    public mutating func apply(
        _ correction: Correction, id: UUID, recordedAt: Date = Date()
    ) throws(LedgerError) -> CorrectionReceipt {
        if let previous = applied[id] {
            guard case let .correction(receipt) = previous, receipt.correction == correction else {
                throw .commandConflict(id)
            }
            return receipt
        }
        guard correction.reason.hasNonWhitespaceContent else { throw .missingCorrectionReason }
        guard correction.attribution.hasNonWhitespaceContent else { throw .missingCorrectionAttribution }
        let originalID = correction.originalCommandID
        guard !reversedOperations.contains(originalID) else { throw .alreadyReversed(originalID) }
        let originalEntries = try correctableEntries(for: originalID)
        let dates = try EntryDates(effective: correction.effectiveAt, recorded: recordedAt)

        if let replacement = correction.replacement {
            guard replacement.id != id, applied[replacement.id] == nil else {
                throw .commandConflict(replacement.id)
            }
        }

        var staged = self
        let reversals = try staged.reverse(originalEntries, originalID: originalID, id: id, dates: dates)
        let replacements = try staged.postReplacement(correction.replacement, dates: dates)
        let receipt = CorrectionReceipt(
            commandID: id,
            correction: correction,
            originalEffectiveAt: originalEntries[0].effectiveAt,
            effectiveAt: dates.effective,
            recordedAt: dates.recorded,
            reversalEntries: reversals,
            replacementEntries: replacements
        )
        staged.reversedOperations.insert(originalID)
        staged.applied[id] = .correction(receipt)
        self = staged
        return receipt
    }

    private func correctableEntries(for id: UUID) throws(LedgerError) -> [LedgerEntry] {
        guard let operation = applied[id] else { throw .unknownOperation(id) }
        switch operation {
        case let .posting(_, _, entry) where entry.kind != .openingBalance:
            return [entry]
        case let .transfer(receipt, _):
            return receipt.entries
        case .posting, .correction, .reconciliation:
            throw .unsupportedCorrectionTarget(id)
        }
    }

    private mutating func reverse(
        _ originals: [LedgerEntry], originalID: UUID, id: UUID, dates: EntryDates
    ) throws(LedgerError) -> [LedgerEntry] {
        var entries: [LedgerEntry] = []
        for original in originals.reversed() {
            let (opposite, overflow) = Int64.zero.subtractingReportingOverflow(original.change.minorUnits)
            guard !overflow else { throw .money(.overflow) }
            let change = Money(minorUnits: opposite, currency: original.change.currency)
            let accountID = original.accountID
            let current = try balance(for: accountID)
            balances[accountID] = try adding(change, to: current)
            entries.append(LedgerEntry(
                commandID: id, accountID: accountID, kind: original.kind, change: change,
                dates: dates, reversesCommandID: originalID
            ))
        }
        self.entries.append(contentsOf: entries)
        return entries
    }

    private mutating func postReplacement(
        _ replacement: CorrectionReplacement?, dates: EntryDates
    ) throws(LedgerError) -> [LedgerEntry] {
        switch replacement {
        case let .posting(id, command):
            if case .open = command { throw .unsupportedCorrectionTarget(id) }
            return [try apply(command, id: id, effectiveAt: dates.effective, recordedAt: dates.recorded)]
        case let .transfer(id, transfer):
            return try apply(transfer, id: id, effectiveAt: dates.effective, recordedAt: dates.recorded).entries
        case nil:
            return []
        }
    }
}

extension Ledger {
    public func reconciliationCheckpoint(for commandID: UUID) -> ReconciliationCheckpoint? {
        guard case let .reconciliation(checkpoint, _) = applied[commandID] else { return nil }
        return checkpoint
    }

    /// New entries within the original account and cutoff flag the checkpoint
    /// for review. The saved statement data and comparison remain immutable.
    public func reconciliationStatus(for commandID: UUID) -> ReconciliationStatus? {
        guard case let .reconciliation(checkpoint, entryCount) = applied[commandID] else { return nil }
        let comparison = checkpoint.comparison
        if entries.dropFirst(entryCount).contains(where: {
            $0.accountID == comparison.accountID && $0.effectiveAt <= comparison.cutoff
        }) {
            return .needsReview
        }
        return checkpoint.discrepancy.minorUnits == 0 ? .matched : .discrepancy
    }

    /// Records a native-currency comparison through the inclusive cutoff.
    /// Recording a checkpoint does not post a financial entry.
    @discardableResult
    public mutating func reconcile(
        _ comparison: StatementComparison, id: UUID, recordedAt: Date = Date()
    ) throws(LedgerError) -> ReconciliationCheckpoint {
        if let previous = applied[id] {
            guard case let .reconciliation(checkpoint, _) = previous,
                  checkpoint.comparison == comparison else { throw .commandConflict(id) }
            return checkpoint
        }
        guard let account = accounts[comparison.accountID] else { throw .unknownAccount(comparison.accountID) }
        guard comparison.statementBalance.currency == account.currency else {
            throw .money(.currencyMismatch(expected: account.currency, actual: comparison.statementBalance.currency))
        }
        guard comparison.provenance.hasNonWhitespaceContent else { throw .missingStatementProvenance }
        guard comparison.cutoff.timeIntervalSinceReferenceDate.isFinite,
              recordedAt.timeIntervalSinceReferenceDate.isFinite else { throw .invalidEntryDate }

        let ledgerBalance = try balance(of: account, through: comparison.cutoff)
        let discrepancy: Money
        do {
            discrepancy = try comparison.statementBalance.subtracting(ledgerBalance)
        } catch {
            throw .money(error)
        }

        let checkpoint = ReconciliationCheckpoint(
            commandID: id, comparison: comparison, recordedAt: recordedAt,
            ledgerBalance: ledgerBalance, discrepancy: discrepancy
        )
        applied[id] = .reconciliation(checkpoint, entryCount: entries.count)
        return checkpoint
    }

    private func balance(of account: Account, through cutoff: Date) throws(LedgerError) -> Money {
        // Use two words because a cutoff can exclude entries that offset earlier
        // postings in insertion order. Only the final balance must fit in Int64.
        // The high word changes by at most one per entry, so it is bounded by entries.count.
        var high: Int64 = 0
        var low: UInt64 = 0
        for entry in entries where entry.accountID == account.id && entry.effectiveAt <= cutoff {
            let delta = entry.change.minorUnits
            let (next, carry) = low.addingReportingOverflow(UInt64(bitPattern: delta))
            low = next
            if delta < 0, !carry {
                high -= 1
            } else if delta >= 0, carry {
                high += 1
            }
        }
        let result = Int64(bitPattern: low)
        guard high == (result < 0 ? -1 : 0) else { throw .money(.overflow) }
        return Money(minorUnits: result, currency: account.currency)
    }
}
