import Foundation

public enum FinancialCalendarError: Error, Equatable, Sendable {
    case invalidTimeZone(String)
    case invalidDate
    case invalidPeriod
    case invalidRecurrence
    case nonProspectiveChange
    case duplicateRuleVersion(UUID)
}

public struct FinancialMonth: Equatable, Hashable, Sendable {
    public let year: Int
    public let month: Int

    public init(year: Int, month: Int) throws(FinancialCalendarError) {
        guard (1...9999).contains(year), (1...12).contains(month) else { throw .invalidDate }
        self.year = year
        self.month = month
    }

    var index: Int { (year - 1) * 12 + month - 1 }

    init(index: Int) {
        year = index / 12 + 1
        month = index % 12 + 1
    }

    public var days: Int {
        switch month {
        case 2:
            (year.isMultiple(of: 400) || (year.isMultiple(of: 4) && !year.isMultiple(of: 100))) ? 29 : 28
        case 4, 6, 9, 11: 30
        default: 31
        }
    }
}

public struct FinancialDate: Equatable, Hashable, Sendable {
    public let month: FinancialMonth
    public let day: Int

    public init(month: FinancialMonth, day: Int) throws(FinancialCalendarError) {
        guard (1...month.days).contains(day) else { throw .invalidDate }
        self.month = month
        self.day = day
    }
}

/// A calendar or catch-up window includes its start and excludes its end.
public struct FinancialPeriod: Equatable, Sendable {
    public let start: Date
    public let end: Date

    public init(start: Date, end: Date) throws(FinancialCalendarError) {
        guard start.timeIntervalSinceReferenceDate.isFinite,
              end.timeIntervalSinceReferenceDate.isFinite, start <= end else { throw .invalidPeriod }
        self.start = start
        self.end = end
    }

    public func contains(_ instant: Date) -> Bool {
        start <= instant && instant < end
    }
}

public struct FinancialCalendar: Sendable {
    private let calendar: Calendar
    public var timeZoneIdentifier: String { calendar.timeZone.identifier }

    public init(timeZoneIdentifier: String = "Europe/Skopje") throws(FinancialCalendarError) {
        guard let timeZone = TimeZone(identifier: timeZoneIdentifier) else {
            throw .invalidTimeZone(timeZoneIdentifier)
        }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = timeZone
        calendar = gregorian
    }

    public func localDate(at instant: Date) throws(FinancialCalendarError) -> FinancialDate {
        guard instant.timeIntervalSinceReferenceDate.isFinite else { throw .invalidDate }
        let components = calendar.dateComponents([.era, .year, .month, .day], from: instant)
        guard components.era == 1, let year = components.year,
              let number = components.month, let day = components.day else { throw .invalidDate }
        return try FinancialDate(month: FinancialMonth(year: year, month: number), day: day)
    }

    public func start(of date: FinancialDate) throws(FinancialCalendarError) -> Date {
        let components = DateComponents(year: date.month.year, month: date.month.month, day: date.day)
        guard let instant = calendar.date(from: components), try localDate(at: instant) == date else {
            throw .invalidDate
        }
        return calendar.startOfDay(for: instant)
    }

    public func monthPeriod(containing instant: Date) throws(FinancialCalendarError) -> FinancialPeriod {
        let month = try localDate(at: instant).month
        let start = try start(of: FinancialDate(month: month, day: 1))
        guard let end = calendar.date(byAdding: .month, value: 1, to: start) else { throw .invalidDate }
        // Adding a month to a shifted midnight can preserve the shifted hour.
        return try FinancialPeriod(start: start, end: calendar.startOfDay(for: end))
    }
}

extension FinancialCalendar {
    /// End of the final eligible local day, including a short or long DST day.
    func endOfLocalDay(startingOn date: FinancialDate, afterLocalDays days: Int = 1)
        throws(FinancialCalendarError) -> Date
    {
        guard days > 0, days <= (10_000 - date.month.year) * 366 else { throw .invalidPeriod }
        let first = try start(of: date)
        guard let last = calendar.date(byAdding: .day, value: days - 1, to: first),
              let interval = calendar.dateInterval(of: .day, for: last) else { throw .invalidDate }
        _ = try localDate(at: last)
        return interval.end
    }
}
