import struct Foundation.Date
import struct Foundation.UUID

public enum CorrectionReplacement: Equatable, Sendable {
    case posting(id: UUID, command: LedgerCommand)
    case transfer(id: UUID, transfer: Transfer)
    case restrictedSpend(id: UUID, accountID: UUID, amount: Money)
    case debt(id: UUID, command: DebtCommand)
    case planConfirmation(id: UUID, confirmation: PlanConfirmation)

    var id: UUID {
        switch self {
        case let .posting(id, _), let .transfer(id, _), let .restrictedSpend(id, _, _),
             let .debt(id, _), let .planConfirmation(id, _): id
        }
    }
}

public struct Correction: Equatable, Sendable {
    public let originalCommandID: UUID
    public let reason: String
    public let attribution: String
    /// Nil posts in the current period using the operation's audit time.
    public let effectiveAt: Date?
    public let replacement: CorrectionReplacement?

    public init(
        originalCommandID: UUID,
        reason: String,
        attribution: String,
        effectiveAt: Date? = nil,
        replacement: CorrectionReplacement? = nil
    ) {
        self.originalCommandID = originalCommandID
        self.reason = reason
        self.attribution = attribution
        self.effectiveAt = effectiveAt
        self.replacement = replacement
    }
}

public struct CorrectionReceipt: Equatable, Sendable {
    public let commandID: UUID
    public let correction: Correction
    public let originalEffectiveAt: Date
    public let effectiveAt: Date
    public let recordedAt: Date
    public let reversalEntries: [LedgerEntry]
    public let replacementEntries: [LedgerEntry]
    /// Due expiries and re-expiries associated with a restricted spend correction.
    public let adjustmentEntries: [LedgerEntry]
}

extension CorrectionReceipt {
    /// A statement checkpoint includes activity through its cutoff, inclusively.
    /// Consumers can use this to flag a comparison for review.
    public func affects(accountID: UUID, through cutoff: Date) -> Bool {
        func covered(_ entry: LedgerEntry) -> Bool {
            entry.accountID == accountID && entry.effectiveAt <= cutoff
        }
        return reversalEntries.contains(where: covered) ||
            replacementEntries.contains(where: covered) ||
            adjustmentEntries.contains(where: covered)
    }
}
