import struct Foundation.Date
import struct Foundation.UUID

public struct MonthlyRuleVersion: Sendable {
    public let id: UUID
    public let effectiveFrom: Date
    public let calendar: FinancialCalendar
    public let dayOfMonth: Int
    public let intervalMonths: Int

    public init(
        id: UUID, effectiveFrom: Date, calendar: FinancialCalendar, dayOfMonth: Int, intervalMonths: Int = 1
    ) throws(FinancialCalendarError) {
        guard effectiveFrom.timeIntervalSinceReferenceDate.isFinite else { throw .invalidDate }
        guard (1...31).contains(dayOfMonth), intervalMonths > 0 else { throw .invalidRecurrence }
        self.id = id
        self.effectiveFrom = effectiveFrom
        self.calendar = calendar
        self.dayOfMonth = dayOfMonth
        self.intervalMonths = intervalMonths
    }
}

public struct MonthlyOccurrence: Equatable, Sendable {
    public struct ID: Equatable, Hashable, Sendable {
        public let ruleID: UUID
        public let month: FinancialMonth
    }

    public let id: ID
    public let versionID: UUID
    public let localDate: FinancialDate
    public let dueAt: Date
}

/// An immutable history of effective rule changes, with one logical slot per
/// anchored month. Querying overlapping windows returns the same occurrence IDs.
public struct MonthlySchedule: Sendable {
    public let id: UUID
    public let anchor: FinancialMonth
    public private(set) var versions: [MonthlyRuleVersion]

    public init(id: UUID, anchor: FinancialMonth, initialVersion: MonthlyRuleVersion) {
        self.id = id
        self.anchor = anchor
        versions = [initialVersion]
    }

    /// Apply rule and timezone updates only at or after the recorded change time.
    public mutating func addVersion(_ version: MonthlyRuleVersion, recordedAt: Date) throws(FinancialCalendarError) {
        guard recordedAt.timeIntervalSinceReferenceDate.isFinite,
              version.effectiveFrom >= recordedAt,
              versions.last.map({ $0.effectiveFrom < version.effectiveFrom }) == true else {
            throw .nonProspectiveChange
        }
        guard !versions.contains(where: { $0.id == version.id }) else {
            throw .duplicateRuleVersion(version.id)
        }
        versions.append(version)
    }

    public func occurrences(in window: FinancialPeriod) throws(FinancialCalendarError) -> [MonthlyOccurrence] {
        guard window.start < window.end else { return [] }
        // An edit can straddle a month boundary in two timezones. Consider the
        // civil months visible to every version before filtering by absolute time.
        var earliest = Int.max
        var latest = Int.min
        for version in versions {
            earliest = min(earliest, try version.calendar.localDate(at: window.start).month.index)
            latest = max(latest, try version.calendar.localDate(at: window.end).month.index)
        }
        let first = max(earliest, anchor.index)
        guard first <= latest else { return [] }
        var result: [MonthlyOccurrence] = []
        for index in first...latest {
            let month = FinancialMonth(index: index)
            if let due = try occurrence(for: month), window.contains(due.dueAt) {
                result.append(due)
            }
        }
        return result.sorted {
            if $0.dueAt == $1.dueAt { return $0.id.month.index < $1.id.month.index }
            return $0.dueAt < $1.dueAt
        }
    }

    private func occurrence(for month: FinancialMonth) throws(FinancialCalendarError) -> MonthlyOccurrence? {
        var pending: MonthlyOccurrence?
        for version in versions {
            // An occurrence already due stays with its historical version,
            // even when a later rule computes a different date for this slot.
            if let pending, pending.dueAt < version.effectiveFrom { return pending }
            guard (month.index - anchor.index).isMultiple(of: version.intervalMonths) else {
                pending = nil
                continue
            }
            let (date, due) = try dateAndDue(in: month, under: version)
            // If an edit moves a pending slot into the past, preserve its
            // previous date instead of backdating it or silently dropping it.
            guard due >= version.effectiveFrom else { continue }
            pending = MonthlyOccurrence(id: .init(ruleID: id, month: month), versionID: version.id,
                                        localDate: date, dueAt: due)
        }
        return pending
    }
    private func dateAndDue(
        in month: FinancialMonth, under version: MonthlyRuleVersion
    ) throws(FinancialCalendarError) -> (FinancialDate, Date) {
        let preferred = try FinancialDate(month: month, day: min(version.dayOfMonth, month.days))
        if let due = try? version.calendar.start(of: preferred) { return (preferred, due) }
        // Some timezone reforms skip an entire local day. Apply the same
        // month-end fallback while keeping explicit calendar date lookup strict.
        for day in stride(from: month.days, through: 1, by: -1) {
            let fallback = try FinancialDate(month: month, day: day)
            if let due = try? version.calendar.start(of: fallback) { return (fallback, due) }
        }
        throw .invalidDate
    }

}
