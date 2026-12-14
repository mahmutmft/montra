import struct Foundation.UUID
import MontraDomain
import Testing

private func mkd(_ amount: Int64) -> Money {
    Money(minorUnits: amount, currency: .mkd)
}

@Test func ledgerRecordsNativeBalancesAndSignedChanges() throws {
    var ledger = Ledger()
    let cash = Account(id: UUID(), name: "Cash", currency: .mkd)
    let euros = Account(id: UUID(), name: "Euro savings", currency: .eur)
    try ledger.apply(.open(cash, openingBalance: mkd(100_000)), id: UUID())
    try ledger.apply(.open(euros, openingBalance: Money(minorUnits: 250, currency: .eur)), id: UUID())
    try ledger.apply(.expense(accountID: cash.id, amount: mkd(12_550)), id: UUID())
    #expect(try ledger.balance(for: cash.id) == mkd(87_450))
    try ledger.apply(.income(accountID: cash.id, amount: mkd(200)), id: UUID())

    #expect(ledger.accounts[cash.id] == cash)
    #expect(ledger.entries.map(\.kind) == [.openingBalance, .openingBalance, .expense, .income])
    #expect(ledger.entries.filter { $0.accountID == cash.id }.map(\.change) == [mkd(100_000), mkd(-12_550), mkd(200)])
    #expect(try ledger.balance(for: cash.id) == mkd(87_650))
    #expect(try ledger.balance(for: euros.id) == Money(minorUnits: 250, currency: .eur))
}

@Test func commandIdentitySurvivesInterveningPostings() throws {
    var ledger = Ledger()
    let account = Account(id: UUID(), name: "Cash", currency: .mkd)
    let openID = UUID()
    let open = LedgerCommand.open(account, openingBalance: mkd(0))
    let opening = try ledger.apply(open, id: openID)
    let incomeID = UUID()
    let income = LedgerCommand.income(accountID: account.id, amount: mkd(100))
    let original = try ledger.apply(income, id: incomeID)
    try ledger.apply(.expense(accountID: account.id, amount: mkd(25)), id: UUID())

    #expect(try ledger.apply(income, id: incomeID) == original)
    #expect(try ledger.apply(open, id: openID) == opening)
    #expect(throws: LedgerError.commandConflict(incomeID)) {
        try ledger.apply(.income(accountID: account.id, amount: mkd(101)), id: incomeID)
    }
    #expect(throws: LedgerError.commandConflict(incomeID)) {
        try ledger.apply(.expense(accountID: account.id, amount: mkd(100)), id: incomeID)
    }
    #expect(ledger.entries.count == 3)
    #expect(try ledger.balance(for: account.id) == mkd(75))
}

@Test func distinctCommandsWithTheSamePayloadBothPost() throws {
    var ledger = Ledger()
    let account = Account(id: UUID(), name: "Card", currency: .mkd)
    try ledger.apply(.open(account, openingBalance: mkd(200)), id: UUID())
    let expense = LedgerCommand.expense(accountID: account.id, amount: mkd(50))
    try ledger.apply(expense, id: UUID())
    try ledger.apply(expense, id: UUID())
    #expect(ledger.entries.count == 3)
    #expect(try ledger.balance(for: account.id) == mkd(100))
}

@Test func invalidOpeningDoesNotReserveIdentity() throws {
    var ledger = Ledger()
    let account = Account(id: UUID(), name: "Card", currency: .mkd)
    let id = UUID()
    #expect(throws: LedgerError.money(.currencyMismatch(expected: .mkd, actual: .usd))) {
        try ledger.apply(.open(account, openingBalance: Money(minorUnits: 100, currency: .usd)), id: id)
    }
    #expect(ledger.accounts.isEmpty)
    #expect(ledger.entries.isEmpty)
    #expect(throws: LedgerError.unknownAccount(account.id)) { try ledger.balance(for: account.id) }

    try ledger.apply(.open(account, openingBalance: mkd(-100)), id: id)
    #expect(throws: LedgerError.duplicateAccount(account.id)) {
        try ledger.apply(.open(account, openingBalance: mkd(999)), id: UUID())
    }
    #expect(ledger.entries.count == 1)
    #expect(try ledger.balance(for: account.id) == mkd(-100))
}

@Test func invalidPostingsLeaveBalancesAndJournalIntact() throws {
    var ledger = Ledger()
    let account = Account(id: UUID(), name: "Cash", currency: .mkd)
    let missing = UUID()
    try ledger.apply(.open(account, openingBalance: mkd(10)), id: UUID())
    let journal = ledger.entries
    let request = UUID()
    #expect(throws: LedgerError.unknownAccount(missing)) {
        try ledger.apply(.expense(accountID: missing, amount: mkd(1)), id: request)
    }
    #expect(throws: LedgerError.money(.currencyMismatch(expected: .mkd, actual: .rsd))) {
        try ledger.apply(.income(accountID: account.id, amount: Money(minorUnits: 10, currency: .rsd)), id: request)
    }
    for amount in [mkd(0), mkd(-1), mkd(.min)] {
        #expect(throws: LedgerError.nonPositiveAmount) {
            try ledger.apply(.income(accountID: account.id, amount: amount), id: request)
        }
        #expect(throws: LedgerError.nonPositiveAmount) {
            try ledger.apply(.expense(accountID: account.id, amount: amount), id: request)
        }
    }
    #expect(ledger.entries == journal)
    #expect(try ledger.balance(for: account.id) == mkd(10))
    try ledger.apply(.expense(accountID: account.id, amount: mkd(20)), id: request)
    #expect(try ledger.balance(for: account.id) == mkd(-10))
}

@Test func postingOverflowAndUnderflowAreAtomic() throws {
    var ledger = Ledger()
    let maximum = Account(id: UUID(), name: "Maximum", currency: .mkd)
    let minimum = Account(id: UUID(), name: "Minimum", currency: .mkd)
    try ledger.apply(.open(maximum, openingBalance: mkd(.max)), id: UUID())
    try ledger.apply(.open(minimum, openingBalance: mkd(.min)), id: UUID())
    let journal = ledger.entries
    let request = UUID()
    #expect(throws: LedgerError.money(.overflow)) {
        try ledger.apply(.income(accountID: maximum.id, amount: mkd(1)), id: request)
    }
    #expect(throws: LedgerError.money(.overflow)) {
        try ledger.apply(.expense(accountID: minimum.id, amount: mkd(1)), id: request)
    }
    #expect(ledger.entries == journal)
    #expect(try ledger.balance(for: maximum.id) == mkd(.max))
    #expect(try ledger.balance(for: minimum.id) == mkd(.min))
    try ledger.apply(.income(accountID: minimum.id, amount: mkd(1)), id: request)
    #expect(try ledger.balance(for: minimum.id) == mkd(Int64.min + 1))
}
