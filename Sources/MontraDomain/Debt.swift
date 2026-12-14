import struct Foundation.Date
import struct Foundation.UUID

public struct Loan: Equatable, Sendable {
    public enum Direction: Equatable, Sendable {
        /// Money lent out and owed back to the account holder.
        case receivable
        /// Money borrowed and owed by the account holder.
        case liability
    }

    public let id: UUID
    public let direction: Direction
    public let currency: Currency
    public let counterparty: String

    public init(id: UUID, direction: Direction, currency: Currency, counterparty: String) {
        self.id = id
        self.direction = direction
        self.currency = currency
        self.counterparty = counterparty
    }
}

public struct DebtRepayment: Equatable, Sendable {
    public let loanID: UUID
    public let accountID: UUID
    public let principal: Money
    public let interest: Money?
    /// A separate fee paid by the account holder, for either loan direction.
    public let fee: Money?
    public let attribution: String

    public init(
        loanID: UUID, accountID: UUID, principal: Money,
        interest: Money? = nil, fee: Money? = nil, attribution: String
    ) {
        self.loanID = loanID
        self.accountID = accountID
        self.principal = principal
        self.interest = interest
        self.fee = fee
        self.attribution = attribution
    }
}

public enum DebtCommand: Equatable, Sendable {
    case originate(Loan, accountID: UUID, principal: Money, attribution: String)
    case repay(DebtRepayment)
}

public struct DebtPosition: Equatable, Sendable {
    public enum Status: Equatable, Sendable {
        case open
        case settled
        case voided
    }

    public let loan: Loan
    public let originationCommandID: UUID
    public let originationEffectiveAt: Date
    public let originalPrincipal: Money
    public internal(set) var outstandingPrincipal: Money
    public internal(set) var isVoided: Bool

    public var status: Status {
        if isVoided { return .voided }
        return outstandingPrincipal.minorUnits == 0 ? .settled : .open
    }
}

public struct DebtReceipt: Equatable, Sendable {
    public let commandID: UUID
    public let command: DebtCommand
    public let loanID: UUID
    public let originationCommandID: UUID
    /// The change to principal is independent of cash direction.
    public let principalChange: Money
    public let outstandingPrincipalAfter: Money
    public let entries: [LedgerEntry]
}

public enum DebtError: Error, Equatable, Sendable {
    case unknownLoan(UUID)
    case duplicateLoan(UUID)
    case voidedLoan(UUID)
    case missingCounterparty
    case missingAttribution
    case principalOverpayment(UUID)
    case repaymentBeforeOrigination(UUID)
    case activeRepayments(UUID)
    case invalidHistoricalPrincipal(UUID)
    case correctionBeforeOriginal(UUID)
}
