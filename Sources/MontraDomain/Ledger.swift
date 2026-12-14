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
    case money(MoneyError)
}

/// A value-type journal. The application must serialize commands against the same
/// ledger and commit them durably when it adds a persistence adapter.
public struct Ledger: Sendable {
    public private(set) var accounts: [UUID: Account] = [:]
    public private(set) var entries: [LedgerEntry] = []

    private var balances: [UUID: Money] = [:]
    private var applied: [UUID: (command: LedgerCommand, entry: LedgerEntry)] = [:]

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
            guard previous.command == command else { throw .commandConflict(id) }
            return previous.entry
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
        applied[id] = (command, entry)
        return entry
    }

    private func posting(id: UUID, accountID: UUID, amount: Money, isExpense: Bool)
        throws(LedgerError) -> (LedgerEntry, Money)
    {
        let current = try balance(for: accountID)
        guard amount.minorUnits > 0 else { throw .nonPositiveAmount }

        let change = isExpense ? Money(minorUnits: -amount.minorUnits, currency: amount.currency) : amount
        let updated: Money
        do {
            updated = try current.adding(change)
        } catch {
            throw .money(error)
        }
        let entry = LedgerEntry(commandID: id, accountID: accountID, kind: isExpense ? .expense : .income, change: change)
        return (entry, updated)
    }
}
