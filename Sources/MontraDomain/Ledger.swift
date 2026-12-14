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
    case money(MoneyError)
}

/// A value-type journal. The application must serialize commands against the same
/// ledger and commit them durably when it adds a persistence adapter.
public struct Ledger: Sendable {
    public private(set) var accounts: [UUID: Account] = [:]
    public private(set) var entries: [LedgerEntry] = []

    private var balances: [UUID: Money] = [:]
    private enum AppliedOperation: Sendable {
        case posting(LedgerCommand, LedgerEntry)
        case transfer(TransferReceipt)
    }

    private var applied: [UUID: AppliedOperation] = [:]

    public init() {}

    public func balance(for accountID: UUID) throws(LedgerError) -> Money {
        guard let balance = balances[accountID] else { throw .unknownAccount(accountID) }
        return balance
    }

    /// Retrying an identical successful command returns its original entry.
    /// Validation finishes before the ledger changes.
    @discardableResult
    public mutating func apply(_ command: LedgerCommand, id: UUID) throws(LedgerError) -> LedgerEntry {
        if let previous = applied[id] {
            guard case let .posting(original, entry) = previous, original == command else {
                throw .commandConflict(id)
            }
            return entry
        }

        let entry: LedgerEntry
        let newBalance: Money
        switch command {
        case let .open(account, openingBalance):
            guard accounts[account.id] == nil else { throw .duplicateAccount(account.id) }
            guard openingBalance.currency == account.currency else {
                throw .money(.currencyMismatch(expected: account.currency, actual: openingBalance.currency))
            }
            entry = LedgerEntry(commandID: id, accountID: account.id, kind: .openingBalance, change: openingBalance)
            newBalance = openingBalance
        case let .income(accountID, amount):
            (entry, newBalance) = try posting(id: id, accountID: accountID, amount: amount, isExpense: false)
        case let .expense(accountID, amount):
            (entry, newBalance) = try posting(id: id, accountID: accountID, amount: amount, isExpense: true)
        }

        if case let .open(account, _) = command { accounts[account.id] = account }
        balances[entry.accountID] = newBalance
        entries.append(entry)
        applied[id] = .posting(command, entry)
        return entry
    }

    private func posting(id: UUID, accountID: UUID, amount: Money, isExpense: Bool)
        throws(LedgerError) -> (LedgerEntry, Money)
    {
        let current = try balance(for: accountID)
        guard amount.minorUnits > 0 else { throw .nonPositiveAmount }

        let change = isExpense ? Money(minorUnits: -amount.minorUnits, currency: amount.currency) : amount
        let updated = try adding(change, to: current)
        let entry = LedgerEntry(commandID: id, accountID: accountID, kind: isExpense ? .expense : .income, change: change)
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
        guard case let .transfer(receipt) = applied[commandID] else { return nil }
        return receipt
    }

    /// Validates all legs and stages their resulting balances before publishing
    /// any changes to the journal or the command ID index.
    @discardableResult
    public mutating func apply(_ transfer: Transfer, id: UUID) throws(LedgerError) -> TransferReceipt {
        if let previous = applied[id] {
            guard case let .transfer(receipt) = previous, receipt.transfer == transfer else {
                throw .commandConflict(id)
            }
            return receipt
        }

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
            LedgerEntry(commandID: id, accountID: sourceID, kind: .transferOut, change: debit),
            LedgerEntry(commandID: id, accountID: destinationID, kind: .transferIn, change: transfer.received),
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
            legs.append(LedgerEntry(commandID: id, accountID: feeAccountID, kind: .transferFee, change: change))
        }
        let quotedReceived = try compareQuote(for: transfer)
        let receipt = TransferReceipt(commandID: id, transfer: transfer, entries: legs, quotedReceived: quotedReceived)
        balances[sourceID] = sourceBalance
        balances[destinationID] = destinationBalance
        entries.append(contentsOf: legs)
        applied[id] = .transfer(receipt)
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
