import struct Foundation.Date
import struct Foundation.UUID

public struct StatementComparison: Equatable, Sendable {
    public let accountID: UUID
    public let cutoff: Date
    public let statementBalance: Money
    public let provenance: String

    public init(accountID: UUID, cutoff: Date, statementBalance: Money, provenance: String) {
        self.accountID = accountID
        self.cutoff = cutoff
        self.statementBalance = statementBalance
        self.provenance = provenance
    }
}

public struct ReconciliationCheckpoint: Equatable, Sendable {
    public let commandID: UUID
    public let comparison: StatementComparison
    public let recordedAt: Date
    public let ledgerBalance: Money
    /// The statement's closing balance minus the covered ledger balance.
    public let discrepancy: Money
}

public enum ReconciliationStatus: Equatable, Sendable {
    case matched
    case discrepancy
    case needsReview
}
