import MontraDomain
import Testing

@Test(arguments: Currency.allCases)
func parsesExactAmountsInEverySupportedCurrency(_ currency: Currency) throws {
    #expect(try Money(decimal: "00125.50", currencyCode: currency.rawValue) ==
            Money(minorUnits: 12_550, currency: currency))
    #expect(try Money(decimal: "-0.01", currencyCode: currency.rawValue).minorUnits == -1)
    #expect(try Money(decimal: "2.5", currencyCode: currency.rawValue).minorUnits == 250)
    #expect(try Money(decimal: "-0", currencyCode: currency.rawValue).minorUnits == 0)
}

@Test(arguments: ["", "-", "1.", ".1", "+1", "1e2", "1,23", " 1", "١", "1.2.3", "--1"])
func malformedAmountsAreRejected(_ text: String) {
    #expect(throws: MoneyError.invalidAmount) {
        try Money(decimal: text, currencyCode: "MKD")
    }
}

@Test func rejectsUnrecognizedCurrencyAndExcessPrecision() {
    for code in ["GBP", "mkd", "MKD ", ""] {
        #expect(throws: MoneyError.unsupportedCurrency(code)) { try Money(decimal: "1", currencyCode: code) }
    }
    #expect(throws: MoneyError.unsupportedPrecision) { try Money(decimal: "1.000", currencyCode: "EUR") }
}

@Test func parsesBothIntegerBoundariesWithoutRounding() throws {
    #expect(try Money(decimal: "92233720368547758.07", currencyCode: "RSD").minorUnits == .max)
    #expect(try Money(decimal: "-92233720368547758.08", currencyCode: "RSD").minorUnits == .min)
    #expect(throws: MoneyError.overflow) { try Money(decimal: "92233720368547758.08", currencyCode: "RSD") }
    #expect(throws: MoneyError.overflow) { try Money(decimal: "-92233720368547758.09", currencyCode: "RSD") }
}

@Test func arithmeticIsCheckedAndCurrencySpecific() throws {
    let one = Money(minorUnits: 1, currency: .mkd)
    let maximum = Money(minorUnits: .max, currency: .mkd)
    let minimum = Money(minorUnits: .min, currency: .mkd)
    #expect(try one.adding(one).minorUnits == 2)
    #expect(try one.subtracting(maximum).minorUnits == 1 - Int64.max)
    #expect(try minimum.subtracting(minimum).minorUnits == 0)
    #expect(throws: MoneyError.overflow) { try maximum.adding(one) }
    #expect(throws: MoneyError.overflow) { try minimum.subtracting(one) }
    let euro = Money(minorUnits: 1, currency: .eur)
    #expect(throws: MoneyError.currencyMismatch(expected: .mkd, actual: .eur)) { try one.adding(euro) }
    #expect(throws: MoneyError.currencyMismatch(expected: .mkd, actual: .eur)) { try one.subtracting(euro) }
}
