import struct Foundation.Date
import struct Foundation.UUID

public enum ExchangeRateError: Error, Equatable, Sendable {
    case invalidRate
    case unsupportedPrecision
    case invalidProvenance
}

/// The quoted number of destination units per source unit. Its original decimal
/// spelling is preserved for audit. The comparison uses a fixed-point rate.
public struct ExchangeQuote: Equatable, Sendable {
    public let sourceCurrency: Currency
    public let destinationCurrency: Currency
    public let rate: String
    public let provenance: String
    public let effectiveAt: Date
    public let capturedAt: Date

    private let coefficient: UInt64
    private let divisor: UInt64

    /// Supports up to 18 significant digits and 18 fractional places.
    public init(
        sourceCurrency: Currency,
        destinationCurrency: Currency,
        rate: String,
        provenance: String,
        effectiveAt: Date,
        capturedAt: Date
    ) throws(ExchangeRateError) {
        let parts = rate.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 1 || parts.count == 2,
              parts.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) } }) else {
            throw .invalidRate
        }
        let scale = parts.count == 2 ? parts[1].utf8.count : 0
        let digits = parts.joined().drop(while: { $0 == "0" })
        guard !digits.isEmpty else { throw .invalidRate }
        guard scale <= 18, digits.utf8.count <= 18, let coefficient = UInt64(digits) else {
            throw .unsupportedPrecision
        }
        guard provenance.hasNonWhitespaceContent,
              effectiveAt.timeIntervalSinceReferenceDate.isFinite,
              capturedAt.timeIntervalSinceReferenceDate.isFinite else {
            throw .invalidProvenance
        }

        self.sourceCurrency = sourceCurrency
        self.destinationCurrency = destinationCurrency
        self.rate = rate
        self.provenance = provenance
        self.effectiveAt = effectiveAt
        self.capturedAt = capturedAt
        self.coefficient = coefficient
        self.divisor = (0..<scale).reduce(UInt64(1)) { value, _ in value * 10 }
    }

    /// Both supported currencies have two minor-unit digits. Round the
    /// comparison once, half up. This value never becomes a posting.
    func roundedDestination(for sent: Money) throws(MoneyError) -> Money {
        // Ledger validation has checked that the sent amount is positive and matches the quote.
        let product = UInt64(sent.minorUnits).multipliedFullWidth(by: coefficient)
        guard product.high < divisor else { throw .overflow }
        let (whole, remainder) = divisor.dividingFullWidth(product)
        let roundUp = remainder >= (divisor + 1) / 2
        let (rounded, overflow) = whole.addingReportingOverflow(roundUp ? 1 : 0)
        guard !overflow, let minorUnits = Int64(exactly: rounded) else { throw .overflow }
        return Money(minorUnits: minorUnits, currency: destinationCurrency)
    }
}

public struct TransferFee: Equatable, Sendable {
    public enum Side: Equatable, Sendable {
        case source
        case destination
    }

    public let side: Side
    public let amount: Money

    public init(side: Side, amount: Money) {
        self.side = side
        self.amount = amount
    }
}

public struct Transfer: Equatable, Sendable {
    public let sourceAccountID: UUID
    public let destinationAccountID: UUID
    public let sent: Money
    /// Gross amount credited before any separately stated destination fee.
    public let received: Money
    public let quote: ExchangeQuote?
    public let fee: TransferFee?
    public let discrepancyReason: String?

    public init(
        sourceAccountID: UUID,
        destinationAccountID: UUID,
        sent: Money,
        received: Money,
        quote: ExchangeQuote? = nil,
        fee: TransferFee? = nil,
        discrepancyReason: String? = nil
    ) {
        self.sourceAccountID = sourceAccountID
        self.destinationAccountID = destinationAccountID
        self.sent = sent
        self.received = received
        self.quote = quote
        self.fee = fee
        self.discrepancyReason = discrepancyReason
    }
}

public struct TransferReceipt: Equatable, Sendable {
    public let commandID: UUID
    public let transfer: Transfer
    public let entries: [LedgerEntry]
    /// Quoted gross proceeds used only for the discrepancy comparison.
    public let quotedReceived: Money?
}

extension String {
    var hasNonWhitespaceContent: Bool {
        contains { !$0.isWhitespace }
    }
}
