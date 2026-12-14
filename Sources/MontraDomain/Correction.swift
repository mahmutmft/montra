import struct Foundation.Date
import struct Foundation.UUID

public enum CorrectionReplacement: Equatable, Sendable {
    case posting(id: UUID, command: LedgerCommand)
    case transfer(id: UUID, transfer: Transfer)

    var id: UUID {
        switch self {
        case let .posting(id, _), let .transfer(id, _): id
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
}

extension CorrectionReceipt {
    /// A statement checkpoint includes activity through its cutoff, inclusively.
    /// Consumers can use this to flag a comparison for review.
    public func affects(accountID: UUID, through cutoff: Date) -> Bool {
        effectiveAt <= cutoff && (
            reversalEntries.contains { $0.accountID == accountID } ||
            replacementEntries.contains { $0.accountID == accountID }
        )
    }
}
