public enum Currency: String, CaseIterable, Sendable {
    case mkd = "MKD"
    case eur = "EUR"
    case usd = "USD"
    case rsd = "RSD"
}

public enum MoneyError: Error, Equatable, Sendable {
    case unsupportedCurrency(String)
    case invalidAmount
    case unsupportedPrecision
    case currencyMismatch(expected: Currency, actual: Currency)
    case overflow
}

public struct Money: Equatable, Sendable {
    public let minorUnits: Int64
    public let currency: Currency

    public init(minorUnits: Int64, currency: Currency) {
        self.minorUnits = minorUnits
        self.currency = currency
    }

    /// Parses a plain base-10 amount using "." as the decimal separator.
    /// All supported currencies use two minor-unit digits.
    public init(decimal amount: String, currencyCode: String) throws(MoneyError) {
        guard let currency = Currency(rawValue: currencyCode) else {
            throw .unsupportedCurrency(currencyCode)
        }
        let negative = amount.hasPrefix("-")
        let magnitude = negative ? amount.dropFirst() : amount[...]
        let components = magnitude.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        guard let whole = components.first, !whole.isEmpty,
              magnitude.utf8.allSatisfy({ (48...57).contains($0) || $0 == 46 }) else {
            throw .invalidAmount
        }
        let fraction = components.count == 2 ? components[1] : ""
        if components.count == 2 {
            guard !fraction.isEmpty, fraction.utf8.allSatisfy({ (48...57).contains($0) }) else {
                throw .invalidAmount
            }
            guard fraction.utf8.count <= 2 else { throw .unsupportedPrecision }
        }

        let padding = String(repeating: "0", count: 2 - fraction.utf8.count)
        let digits = String(whole) + String(fraction) + padding
        let normalized = digits.drop(while: { $0 == "0" })
        let signed = (negative ? "-" : "") + (normalized.isEmpty ? "0" : String(normalized))
        guard let minorUnits = Int64(signed) else { throw .overflow }
        self.init(minorUnits: minorUnits, currency: currency)
    }

    public func adding(_ other: Money) throws(MoneyError) -> Money {
        try requireSameCurrency(other)
        let (value, overflow) = minorUnits.addingReportingOverflow(other.minorUnits)
        guard !overflow else { throw .overflow }
        return Money(minorUnits: value, currency: currency)
    }

    public func subtracting(_ other: Money) throws(MoneyError) -> Money {
        try requireSameCurrency(other)
        let (value, overflow) = minorUnits.subtractingReportingOverflow(other.minorUnits)
        guard !overflow else { throw .overflow }
        return Money(minorUnits: value, currency: currency)
    }

    private func requireSameCurrency(_ other: Money) throws(MoneyError) {
        guard currency == other.currency else {
            throw .currencyMismatch(expected: currency, actual: other.currency)
        }
    }
}
