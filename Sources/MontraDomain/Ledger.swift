import struct Foundation.Date
import struct Foundation.UUID

public struct Account: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case ordinary
        case restricted
    }

    public let id: UUID
    public let name: String
    public let currency: Currency
    public let kind: Kind

    public init(id: UUID, name: String, currency: Currency, kind: Kind = .ordinary) {
        self.id = id
        self.name = name
        self.currency = currency
        self.kind = kind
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
        case restrictedGrant
        case restrictedSpend
        case restrictedExpiry
        case debtPrincipal
        case debtInterestReceived
        case debtInterestPaid
        case debtFee

        public var isOrdinaryExpense: Bool {
            self == .expense || self == .transferFee || self == .debtInterestPaid || self == .debtFee
        }

        public var isOrdinaryIncome: Bool {
            self == .income || self == .debtInterestReceived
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
    public let allowanceGrantID: AllowanceGrantID?
    public let loanID: UUID?
    public let plannedOccurrenceID: PlannedOccurrence.ID?

    fileprivate init(
        commandID: UUID, accountID: UUID, kind: Kind, change: Money,
        dates: EntryDates, reversesCommandID: UUID? = nil, allowanceGrantID: AllowanceGrantID? = nil,
        loanID: UUID? = nil, plannedOccurrenceID: PlannedOccurrence.ID? = nil
    ) {
        self.commandID = commandID
        self.accountID = accountID
        self.kind = kind
        self.change = change
        self.effectiveAt = dates.effective
        self.recordedAt = dates.recorded
        self.reversesCommandID = reversesCommandID
        self.allowanceGrantID = allowanceGrantID
        self.loanID = loanID
        self.plannedOccurrenceID = plannedOccurrenceID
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
    case allowance(AllowanceError)
    case debt(DebtError)
    case plan(PlanError)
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
        case restrictedSpend(RestrictedSpendReceipt)
        case allowanceEvent
        case debt(DebtReceipt, effectiveAt: Date?)
        case planConfirmation(PlanConfirmationReceipt, effectiveAt: Date?)
    }

    private var applied: [UUID: AppliedOperation] = [:]
    private var reversedOperations: Set<UUID> = []
    private var allowancePrograms: [UUID: AllowanceProgram] = [:]
    private var allowanceGrants: [AllowanceGrantID: AllowanceGrant] = [:]
    private var debtPositions: [UUID: DebtPosition] = [:]
    private var recurringPlans: [UUID: RecurringPlan] = [:]
    private var plannedPositions: [PlannedOccurrence.ID: PlannedPosition] = [:]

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
            if account.kind == .restricted, openingBalance.minorUnits != 0 {
                throw .allowance(.restrictedOpeningBalance)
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
        try requireOrdinaryAccount(accountID)
        guard amount.minorUnits > 0 else { throw .nonPositiveAmount }

        let change = isExpense ? Money(minorUnits: -amount.minorUnits, currency: amount.currency) : amount
        let updated = try adding(change, to: current)
        let entry = LedgerEntry(commandID: id, accountID: accountID, kind: isExpense ? .expense : .income, change: change, dates: dates)
        return (entry, updated)
    }

    private func requireOrdinaryAccount(_ accountID: UUID) throws(LedgerError) {
        if accounts[accountID]?.kind == .restricted {
            throw .allowance(.restrictedAccountOperation(accountID))
        }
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
        try requireOrdinaryAccount(sourceID)
        try requireOrdinaryAccount(destinationID)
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
        let dueExpiries = try staged.expireDueCorrectionGrants(originalID, dates: dates)
        let reversals = try staged.reverse(originalEntries, originalID: originalID, id: id, dates: dates)
        try staged.reverseDebtPrincipal(for: originalID, dates: dates)
        try staged.restorePlanConfirmation(for: originalID, dates: dates)
        let restoredGrants = try staged.restoreRestrictedSpend(originalID)
        let replacements = try staged.postReplacement(correction.replacement, dates: dates)
        let adjustments = try staged.reexpireRestoredGrants(restoredGrants, id: id, dates: dates)
        let receipt = CorrectionReceipt(
            commandID: id,
            correction: correction,
            originalEffectiveAt: originalEntries[0].effectiveAt,
            effectiveAt: dates.effective,
            recordedAt: dates.recorded,
            reversalEntries: reversals,
            replacementEntries: replacements,
            adjustmentEntries: dueExpiries + adjustments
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
        case let .restrictedSpend(receipt):
            return [receipt.entry]
        case let .debt(receipt, _):
            return receipt.entries
        case let .planConfirmation(receipt, _):
            return [receipt.entry]
        case .posting, .correction, .reconciliation, .allowanceEvent:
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
                dates: dates, reversesCommandID: originalID, loanID: original.loanID,
                plannedOccurrenceID: original.plannedOccurrenceID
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
        case let .restrictedSpend(id, accountID, amount):
            let spend = RestrictedSpend(accountID: accountID, amount: amount, effectiveAt: dates.effective)
            return [try postRestrictedSpend(spend, id: id, recordedAt: dates.recorded, isCorrection: true).entry]
        case let .debt(id, command):
            return try apply(command, id: id, effectiveAt: dates.effective, recordedAt: dates.recorded).entries
        case let .planConfirmation(id, confirmation):
            return [try confirm(confirmation, id: id, effectiveAt: dates.effective, recordedAt: dates.recorded).entry]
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

extension Ledger {
    public func allowanceProgram(for id: UUID) -> AllowanceProgram? {
        allowancePrograms[id]
    }

    public func grants(for accountID: UUID) -> [AllowanceGrant] {
        allowanceGrants.values.filter { $0.accountID == accountID }.sorted(by: AllowanceGrant.expiresFirst)
    }

    public mutating func registerAllowance(_ program: AllowanceProgram) throws(LedgerError) {
        guard allowancePrograms[program.id] == nil else { throw .allowance(.duplicateProgram(program.id)) }
        let currency = try restrictedCurrency(for: program.accountID)
        for version in program.versions {
            try requireCurrency(version.amount, currency)
        }
        allowancePrograms[program.id] = program
    }

    public mutating func addAllowanceVersion(
        _ version: AllowanceRuleVersion, to programID: UUID, recordedAt: Date
    ) throws(LedgerError) {
        guard var program = allowancePrograms[programID] else { throw .allowance(.unknownProgram(programID)) }
        try requireCurrency(version.amount, restrictedCurrency(for: program.accountID))
        do {
            try program.addVersion(version, recordedAt: recordedAt)
        } catch {
            throw .allowance(error)
        }
        allowancePrograms[programID] = program
    }

    /// Posts only newly due grants and expiries. The caller chooses when to
    /// run catch-up; grant and expiry identity does not depend on the window.
    @discardableResult
    public mutating func catchUpAllowance(
        _ programID: UUID, through cutoff: Date, recordedAt: Date = Date()
    ) throws(LedgerError) -> [LedgerEntry] {
        guard let program = allowancePrograms[programID] else { throw .allowance(.unknownProgram(programID)) }
        _ = try EntryDates(effective: cutoff, recorded: recordedAt)
        guard cutoff <= recordedAt else { throw .allowance(.cutoffAfterAuditTime) }
        var events: [AllowanceEvent] = []
        for grant in program.scheduledGrants(through: cutoff) where allowanceGrants[grant.id] == nil {
            events.append(.grant(grant))
            if grant.expiresAt <= cutoff { events.append(.expiry(grant)) }
        }
        for grant in allowanceGrants.values where grant.id.programID == programID &&
                grant.expiryCommandID == nil && grant.expiresAt <= cutoff {
            events.append(.expiry(grant))
        }

        var staged = self
        var posted: [LedgerEntry] = []
        for event in events.sorted(by: AllowanceEvent.comesFirst) {
            posted.append(try staged.postAllowance(event, recordedAt: recordedAt))
        }
        self = staged
        return posted
    }

    /// Current unconsumed allocations eligible at this instant. For statement
    /// history, use the dated journal via reconciliation instead.
    public func restrictedSpendableBalance(for accountID: UUID, at instant: Date) throws(LedgerError) -> Money {
        let currency = try restrictedCurrency(for: accountID)
        _ = try EntryDates(effective: instant, recorded: instant)
        let zero = Money(minorUnits: 0, currency: currency)
        var total = zero
        for grant in spendableGrants(accountID: accountID, at: instant) {
            total = try adding(grant.remaining, to: total)
        }
        return total
    }

    public func restrictedSpendReceipt(for id: UUID) -> RestrictedSpendReceipt? {
        guard case let .restrictedSpend(receipt) = applied[id] else { return nil }
        return receipt
    }

    @discardableResult
    public mutating func apply(
        _ spend: RestrictedSpend, id: UUID, recordedAt: Date = Date()
    ) throws(LedgerError) -> RestrictedSpendReceipt {
        try postRestrictedSpend(spend, id: id, recordedAt: recordedAt, isCorrection: false)
    }

    private mutating func postRestrictedSpend(
        _ spend: RestrictedSpend, id: UUID, recordedAt: Date, isCorrection: Bool
    ) throws(LedgerError) -> RestrictedSpendReceipt {
        if let previous = applied[id] {
            guard case let .restrictedSpend(receipt) = previous, receipt.spend == spend else {
                throw .commandConflict(id)
            }
            return receipt
        }
        let currency = try restrictedCurrency(for: spend.accountID)
        try requireCurrency(spend.amount, currency)
        guard spend.amount.minorUnits > 0 else { throw .nonPositiveAmount }
        let dates = try EntryDates(effective: spend.effectiveAt, recorded: recordedAt)
        guard dates.effective <= dates.recorded else { throw .allowance(.futureRestrictedPosting) }
        if !isCorrection, entries.contains(where: {
            $0.accountID == spend.accountID && $0.effectiveAt > spend.effectiveAt &&
            ($0.kind == .restrictedSpend || $0.kind == .restrictedExpiry)
        }) {
            // Fresh historic spending must not silently reorder already
            // audited allocations. Corrections preserve the original trail.
            throw .allowance(.historicalSpendRequiresCorrection)
        }
        var outstanding = spend.amount.minorUnits
        var allocations: [AllowanceAllocation] = []
        var updates: [AllowanceGrant] = []
        for var grant in spendableGrants(accountID: spend.accountID, at: spend.effectiveAt) {
            let used = min(outstanding, grant.remaining.minorUnits)
            let allocated = Money(minorUnits: used, currency: currency)
            grant.remaining = Money(minorUnits: grant.remaining.minorUnits - used, currency: currency)
            allocations.append(AllowanceAllocation(grantID: grant.id, amount: allocated))
            updates.append(grant)
            outstanding -= used
            if outstanding == 0 { break }
        }
        guard outstanding == 0 else { throw .allowance(.insufficientEligibleFunds) }
        let change = Money(minorUnits: -spend.amount.minorUnits, currency: currency)
        let entry = LedgerEntry(
            commandID: id, accountID: spend.accountID, kind: .restrictedSpend, change: change, dates: dates
        )
        let updated = try adding(change, to: balance(for: spend.accountID))
        let receipt = RestrictedSpendReceipt(spend: spend, entry: entry, allocations: allocations)
        for grant in updates { allowanceGrants[grant.id] = grant }
        balances[spend.accountID] = updated
        entries.append(entry)
        applied[id] = .restrictedSpend(receipt)
        return receipt
    }

    private func restrictedCurrency(for accountID: UUID) throws(LedgerError) -> Currency {
        guard let account = accounts[accountID] else { throw .unknownAccount(accountID) }
        guard account.kind == .restricted else { throw .allowance(.ordinaryAccount(accountID)) }
        return account.currency
    }

    private func requireCurrency(_ amount: Money, _ currency: Currency) throws(LedgerError) {
        guard amount.currency == currency else {
            throw .money(.currencyMismatch(expected: currency, actual: amount.currency))
        }
    }

    private func spendableGrants(accountID: UUID, at instant: Date) -> [AllowanceGrant] {
        grants(for: accountID).filter {
            $0.remaining.minorUnits > 0 && $0.grantedAt <= instant && instant < $0.expiresAt
        }
    }

    private mutating func postAllowance(_ event: AllowanceEvent, recordedAt: Date) throws(LedgerError) -> LedgerEntry {
        var id = UUID()
        while applied[id] != nil { id = UUID() }
        let dates = try EntryDates(effective: event.date, recorded: recordedAt)
        let kind: LedgerEntry.Kind
        let change: Money
        var grant: AllowanceGrant
        switch event {
        case let .grant(newGrant):
            grant = newGrant
            kind = .restrictedGrant
            change = grant.amount
        case let .expiry(expiring):
            guard let existing = allowanceGrants[expiring.id] else { throw .allowance(.unknownGrant(expiring.id)) }
            grant = existing
            kind = .restrictedExpiry
            change = Money(minorUnits: -grant.remaining.minorUnits, currency: grant.amount.currency)
            grant.remaining = Money(minorUnits: 0, currency: grant.amount.currency)
            grant.expiryCommandID = id
        }
        let updated = try adding(change, to: balance(for: grant.accountID))
        let entry = LedgerEntry(commandID: id, accountID: grant.accountID, kind: kind,
                                change: change, dates: dates, allowanceGrantID: grant.id)
        allowanceGrants[grant.id] = grant
        balances[grant.accountID] = updated
        entries.append(entry)
        applied[id] = .allowanceEvent
        return entry
    }

    private mutating func expireDueCorrectionGrants(
        _ originalID: UUID, dates: EntryDates
    ) throws(LedgerError) -> [LedgerEntry] {
        guard let receipt = restrictedSpendReceipt(for: originalID) else { return [] }
        guard dates.effective >= receipt.spend.effectiveAt else { throw .allowance(.correctionBeforeSpend) }
        guard dates.effective <= dates.recorded else { throw .allowance(.futureRestrictedPosting) }
        var posted: [LedgerEntry] = []
        for allocation in receipt.allocations {
            guard let grant = allowanceGrants[allocation.grantID] else {
                throw .allowance(.unknownGrant(allocation.grantID))
            }
            // Expire what was left at the original cutoff before restoring
            // a spend later. Otherwise catch-up would backdate the restored
            // portion and understate the historical balance.
            if grant.expiryCommandID == nil, grant.expiresAt <= dates.effective {
                posted.append(try postAllowance(.expiry(grant), recordedAt: dates.recorded))
            }
        }
        return posted
    }

    private mutating func restoreRestrictedSpend(_ originalID: UUID) throws(LedgerError) -> [AllowanceGrantID] {
        guard let receipt = restrictedSpendReceipt(for: originalID) else { return [] }
        var expired: [AllowanceGrantID] = []
        for allocation in receipt.allocations {
            guard var grant = allowanceGrants[allocation.grantID] else {
                throw .allowance(.unknownGrant(allocation.grantID))
            }
            grant.remaining = try adding(allocation.amount, to: grant.remaining)
            allowanceGrants[grant.id] = grant
            if grant.expiryCommandID != nil { expired.append(grant.id) }
        }
        return expired
    }

    private mutating func reexpireRestoredGrants(
        _ expired: [AllowanceGrantID], id: UUID, dates: EntryDates
    ) throws(LedgerError) -> [LedgerEntry] {
        var posted: [LedgerEntry] = []
        for grantID in expired {
            guard var grant = allowanceGrants[grantID] else { throw .allowance(.unknownGrant(grantID)) }
            guard grant.remaining.minorUnits > 0 else { continue }
            let reexpiryDates = try EntryDates(effective: max(grant.expiresAt, dates.effective), recorded: dates.recorded)
            let change = Money(minorUnits: -grant.remaining.minorUnits, currency: grant.amount.currency)
            balances[grant.accountID] = try adding(change, to: balance(for: grant.accountID))
            grant.remaining = Money(minorUnits: 0, currency: grant.amount.currency)
            allowanceGrants[grantID] = grant
            let entry = LedgerEntry(commandID: id, accountID: grant.accountID, kind: .restrictedExpiry,
                                    change: change, dates: reexpiryDates, allowanceGrantID: grantID)
            posted.append(entry)
        }
        entries.append(contentsOf: posted)
        return posted
    }
}

extension Ledger {
    public func debtPosition(for loanID: UUID) -> DebtPosition? {
        debtPositions[loanID]
    }

    public func debtReceipt(for id: UUID) -> DebtReceipt? {
        guard case let .debt(receipt, _) = applied[id] else { return nil }
        return receipt
    }

    /// Posts the cash legs and changes the loan position together. Neither
    /// outstanding receivables nor liabilities are added to account balances.
    @discardableResult
    public mutating func apply(
        _ command: DebtCommand, id: UUID, effectiveAt: Date? = nil, recordedAt: Date = Date()
    ) throws(LedgerError) -> DebtReceipt {
        if let previous = applied[id] {
            guard case let .debt(receipt, originalDate) = previous,
                  receipt.command == command, originalDate == effectiveAt else { throw .commandConflict(id) }
            return receipt
        }
        let dates = try EntryDates(effective: effectiveAt, recorded: recordedAt)
        let position: DebtPosition
        let principalChange: Money
        let legs: [LedgerEntry]
        let accountID: UUID
        switch command {
        case let .originate(loan, fundingAccountID, principal, attribution):
            guard debtPositions[loan.id] == nil else { throw .debt(.duplicateLoan(loan.id)) }
            guard loan.counterparty.hasNonWhitespaceContent else { throw .debt(.missingCounterparty) }
            guard attribution.hasNonWhitespaceContent else { throw .debt(.missingAttribution) }
            try validateDebtAmount(principal, currency: loan.currency)
            accountID = fundingAccountID
            position = DebtPosition(
                loan: loan, originationCommandID: id, originationEffectiveAt: dates.effective,
                originalPrincipal: principal, outstandingPrincipal: principal, isVoided: false
            )
            principalChange = principal
            let cashSign: Int64 = loan.direction == .receivable ? -1 : 1
            let change = Money(minorUnits: cashSign * principal.minorUnits, currency: loan.currency)
            legs = [debtLeg(id: id, accountID: accountID, loanID: loan.id, kind: .debtPrincipal,
                            change: change, dates: dates)]
        case let .repay(repayment):
            let prepared = try prepareRepayment(repayment, id: id, dates: dates)
            accountID = repayment.accountID
            position = prepared.position
            principalChange = Money(minorUnits: -repayment.principal.minorUnits, currency: position.loan.currency)
            legs = prepared.legs
        }

        let originalBalance = try balance(for: accountID)
        try requireOrdinaryAccount(accountID)
        try requireCurrency(originalBalance, position.loan.currency)
        var updated = originalBalance
        for entry in legs {
            updated = try adding(entry.change, to: updated)
        }

        let receipt = DebtReceipt(
            commandID: id, command: command, loanID: position.loan.id, originationCommandID: position.originationCommandID,
            principalChange: principalChange, outstandingPrincipalAfter: position.outstandingPrincipal, entries: legs
        )
        balances[accountID] = updated
        debtPositions[position.loan.id] = position
        entries.append(contentsOf: legs)
        applied[id] = .debt(receipt, effectiveAt: effectiveAt)
        return receipt
    }

    private func prepareRepayment(
        _ repayment: DebtRepayment, id: UUID, dates: EntryDates
    ) throws(LedgerError) -> (position: DebtPosition, legs: [LedgerEntry]) {
        let loanID = repayment.loanID
        guard var position = debtPositions[loanID] else { throw .debt(.unknownLoan(loanID)) }
        guard !position.isVoided else { throw .debt(.voidedLoan(loanID)) }
        guard dates.effective >= position.originationEffectiveAt else { throw .debt(.repaymentBeforeOrigination(loanID)) }
        guard repayment.attribution.hasNonWhitespaceContent else { throw .debt(.missingAttribution) }
        let currency = position.loan.currency
        try validateDebtAmount(repayment.principal, currency: currency)
        guard repayment.principal.minorUnits <= position.outstandingPrincipal.minorUnits else {
            throw .debt(.principalOverpayment(loanID))
        }

        let receivesPayment = position.loan.direction == .receivable
        let sign: Int64 = receivesPayment ? 1 : -1
        let principalCash = Money(minorUnits: sign * repayment.principal.minorUnits, currency: currency)
        var legs = [debtLeg(id: id, accountID: repayment.accountID, loanID: loanID, kind: .debtPrincipal,
                            change: principalCash, dates: dates)]
        if let interest = repayment.interest {
            try validateDebtAmount(interest, currency: currency)
            let cash = Money(minorUnits: sign * interest.minorUnits, currency: currency)
            legs.append(debtLeg(
                id: id, accountID: repayment.accountID, loanID: loanID,
                kind: receivesPayment ? .debtInterestReceived : .debtInterestPaid, change: cash, dates: dates
            ))
        }
        if let fee = repayment.fee {
            try validateDebtAmount(fee, currency: currency)
            let cash = Money(minorUnits: -fee.minorUnits, currency: currency)
            legs.append(debtLeg(id: id, accountID: repayment.accountID, loanID: loanID,
                                kind: .debtFee, change: cash, dates: dates))
        }

        position.outstandingPrincipal = try historicalPrincipal(for: position, appending: legs)
        return (position, legs)
    }

    private func validateDebtAmount(_ amount: Money, currency: Currency) throws(LedgerError) {
        try requireCurrency(amount, currency)
        guard amount.minorUnits > 0 else { throw .nonPositiveAmount }
    }

    private func debtLeg(
        id: UUID, accountID: UUID, loanID: UUID, kind: LedgerEntry.Kind, change: Money, dates: EntryDates
    ) -> LedgerEntry {
        LedgerEntry(commandID: id, accountID: accountID, kind: kind, change: change, dates: dates, loanID: loanID)
    }

    private mutating func reverseDebtPrincipal(for originalID: UUID, dates: EntryDates) throws(LedgerError) {
        guard let receipt = debtReceipt(for: originalID) else { return }
        guard var position = debtPositions[receipt.loanID] else { throw .debt(.unknownLoan(receipt.loanID)) }
        if let originalEntry = receipt.entries.first, dates.effective < originalEntry.effectiveAt {
            throw .debt(.correctionBeforeOriginal(receipt.loanID))
        }
        if case .originate = receipt.command {
            guard position.outstandingPrincipal == position.originalPrincipal else {
                throw .debt(.activeRepayments(receipt.loanID))
            }
            position.isVoided = true
        }
        position.outstandingPrincipal = try historicalPrincipal(for: position)
        debtPositions[receipt.loanID] = position
    }

    /// Cash principal increases a liability and decreases a receivable. Both
    /// histories must stay within zero and original principal at every cutoff.
    private func historicalPrincipal(for position: DebtPosition, appending newEntries: [LedgerEntry] = [])
        throws(LedgerError) -> Money
    {
        let loan = position.loan
        func belongsToLoan(_ entry: LedgerEntry) -> Bool {
            entry.loanID == loan.id && entry.kind == .debtPrincipal
        }
        let principalEntries = entries.filter(belongsToLoan) + newEntries.filter(belongsToLoan)
        let ordered = principalEntries.enumerated().sorted {
            if $0.element.effectiveAt == $1.element.effectiveAt { return $0.offset < $1.offset }
            return $0.element.effectiveAt < $1.element.effectiveAt
        }
        var current: Int64 = 0
        for item in ordered {
            let cash = item.element.change.minorUnits
            let (next, overflow) = loan.direction == .liability
                ? current.addingReportingOverflow(cash) : current.subtractingReportingOverflow(cash)
            guard !overflow else { throw .money(.overflow) }
            guard (0...position.originalPrincipal.minorUnits).contains(next) else {
                throw .debt(.invalidHistoricalPrincipal(loan.id))
            }
            current = next
        }
        return Money(minorUnits: current, currency: loan.currency)
    }
}

extension Ledger {
    public func plannedPosition(for id: PlannedOccurrence.ID) -> PlannedPosition? {
        plannedPositions[id]
    }

    public func planConfirmationReceipt(for id: UUID) -> PlanConfirmationReceipt? {
        guard case let .planConfirmation(receipt, _) = applied[id] else { return nil }
        return receipt
    }

    @discardableResult
    public mutating func plan(
        id: UUID, terms: PlanTerms, dueAt: Date, recordedAt: Date = Date()
    ) throws(LedgerError) -> PlannedPosition {
        _ = try EntryDates(effective: dueAt, recorded: recordedAt)
        let occurrence = PlannedOccurrence(id: .oneTime(id), terms: terms, dueAt: dueAt, sourceVersionID: nil)
        if let existing = plannedPositions[occurrence.id] {
            guard existing.occurrence == occurrence else { throw .plan(.occurrenceConflict(occurrence.id)) }
            return existing
        }
        let position = PlannedPosition(occurrence: occurrence, plannedAt: recordedAt, remaining: terms.amount)
        plannedPositions[occurrence.id] = position
        return position
    }

    public mutating func registerRecurringPlan(_ plan: RecurringPlan) throws(LedgerError) {
        let id = plan.schedule.id
        guard recurringPlans[id] == nil else { throw .plan(.duplicateRecurringPlan(id)) }
        recurringPlans[id] = plan
    }

    public mutating func addRecurringPlanVersion(
        _ rule: MonthlyRuleVersion, terms: PlanTerms, to planID: UUID, recordedAt: Date
    ) throws(LedgerError) {
        guard var plan = recurringPlans[planID] else { throw .plan(.unknownRecurringPlan(planID)) }
        do {
            try plan.addVersion(rule, terms: terms, recordedAt: recordedAt)
        } catch {
            throw .plan(.calendar(error))
        }
        recurringPlans[planID] = plan
    }

    /// Future dates can be previewed without creating plan positions or postings.
    public func previewRecurringPlan(
        _ planID: UUID, in window: FinancialPeriod
    ) throws(LedgerError) -> [PlannedOccurrence] {
        guard let plan = recurringPlans[planID] else { throw .plan(.unknownRecurringPlan(planID)) }
        let scheduled: [PlannedOccurrence]
        do {
            scheduled = try plan.occurrences(in: window)
        } catch {
            throw .plan(.calendar(error))
        }
        let materialized = plannedPositions.values.compactMap { position -> PlannedOccurrence? in
            let occurrence = position.occurrence
            guard case let .monthly(id) = occurrence.id, id.ruleID == planID,
                  window.contains(occurrence.dueAt) else { return nil }
            return occurrence
        }
        let unmaterialized = scheduled.filter { plannedPositions[$0.id] == nil }
        return (materialized + unmaterialized).sorted {
            if $0.dueAt != $1.dueAt { return $0.dueAt < $1.dueAt }
            guard case let .monthly(lhs) = $0.id, case let .monthly(rhs) = $1.id else { return false }
            return lhs.month.index < rhs.month.index
        }
    }

    /// Saves due occurrences once as plans. Any future occurrences in the
    /// window remain previews. Catch-up does not create ledger entries.
    @discardableResult
    public mutating func catchUpRecurringPlan(
        _ planID: UUID, in window: FinancialPeriod, recordedAt: Date = Date()
    ) throws(LedgerError) -> [PlannedPosition] {
        _ = try EntryDates(effective: nil, recorded: recordedAt)
        let occurrences = try previewRecurringPlan(planID, in: window)
        var created: [PlannedPosition] = []
        for occurrence in occurrences where occurrence.dueAt <= recordedAt && plannedPositions[occurrence.id] == nil {
            let position = PlannedPosition(occurrence: occurrence, plannedAt: recordedAt, remaining: occurrence.terms.amount)
            plannedPositions[occurrence.id] = position
            created.append(position)
        }
        return created
    }

    /// An explicit command posts a receipt/payment linked to one plan. The
    /// command never infers a link from dates, amounts, or other postings.
    @discardableResult
    public mutating func confirm(
        _ confirmation: PlanConfirmation, id: UUID, effectiveAt: Date? = nil, recordedAt: Date = Date()
    ) throws(LedgerError) -> PlanConfirmationReceipt {
        if let previous = applied[id] {
            guard case let .planConfirmation(receipt, originalDate) = previous,
                  receipt.confirmation == confirmation, originalDate == effectiveAt else { throw .commandConflict(id) }
            return receipt
        }
        let occurrenceID = confirmation.occurrenceID
        guard var position = plannedPositions[occurrenceID] else { throw .plan(.unknownOccurrence(occurrenceID)) }
        let dates = try EntryDates(effective: effectiveAt, recorded: recordedAt)
        guard dates.effective <= dates.recorded else { throw .plan(.futureConfirmation) }
        guard confirmation.attribution.hasNonWhitespaceContent else { throw .plan(.missingAttribution) }
        let currency = position.occurrence.terms.amount.currency
        try requireCurrency(confirmation.amount, currency)
        guard confirmation.amount.minorUnits > 0 else { throw .nonPositiveAmount }
        guard confirmation.amount.minorUnits <= position.remaining.minorUnits else {
            throw .plan(.overConfirmation(occurrenceID))
        }

        let current = try balance(for: confirmation.accountID)
        try requireOrdinaryAccount(confirmation.accountID)
        let incoming = position.occurrence.terms.kind == .expectedIncome
        let change = Money(minorUnits: incoming ? confirmation.amount.minorUnits : -confirmation.amount.minorUnits,
                           currency: currency)
        let entry = LedgerEntry(
            commandID: id, accountID: confirmation.accountID, kind: incoming ? .income : .expense,
            change: change, dates: dates, plannedOccurrenceID: occurrenceID
        )
        let updated = try adding(change, to: current)
        position.remaining = try historicalPlanRemaining(for: position, appending: [entry])

        let receipt = PlanConfirmationReceipt(confirmation: confirmation, entry: entry, remainingAfter: position.remaining)
        balances[entry.accountID] = updated
        entries.append(entry)
        plannedPositions[occurrenceID] = position
        applied[id] = .planConfirmation(receipt, effectiveAt: effectiveAt)
        return receipt
    }

    private mutating func restorePlanConfirmation(for originalID: UUID, dates: EntryDates) throws(LedgerError) {
        guard let receipt = planConfirmationReceipt(for: originalID) else { return }
        guard dates.effective >= receipt.entry.effectiveAt else { throw .plan(.correctionBeforeConfirmation) }
        guard dates.effective <= dates.recorded else { throw .plan(.futureConfirmation) }
        let id = receipt.confirmation.occurrenceID
        guard var position = plannedPositions[id] else { throw .plan(.unknownOccurrence(id)) }
        position.remaining = try historicalPlanRemaining(for: position)
        plannedPositions[id] = position
    }

    private func historicalPlanRemaining(for position: PlannedPosition, appending new: [LedgerEntry] = [])
        throws(LedgerError) -> Money
    {
        let occurrence = position.occurrence
        let limit = occurrence.terms.amount
        let incoming = occurrence.terms.kind == .expectedIncome
        let linked = entries.filter { $0.plannedOccurrenceID == occurrence.id } + new
        let ordered = linked.enumerated().sorted {
            if $0.element.effectiveAt == $1.element.effectiveAt { return $0.offset < $1.offset }
            return $0.element.effectiveAt < $1.element.effectiveAt
        }
        var remaining = limit.minorUnits
        for item in ordered {
            let change = item.element.change.minorUnits
            let (next, overflow) = incoming
                ? remaining.subtractingReportingOverflow(change) : remaining.addingReportingOverflow(change)
            guard !overflow else { throw .money(.overflow) }
            guard (0...limit.minorUnits).contains(next) else {
                throw .plan(.invalidHistoricalConfirmation(occurrence.id))
            }
            remaining = next
        }
        return Money(minorUnits: remaining, currency: limit.currency)
    }
}
