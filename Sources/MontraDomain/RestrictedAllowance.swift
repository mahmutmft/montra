import struct Foundation.Date
import struct Foundation.UUID

public enum AllowanceError: Error, Equatable, Sendable {
    case ordinaryAccount(UUID)
    case restrictedAccountOperation(UUID)
    case restrictedOpeningBalance
    case unknownProgram(UUID)
    case unknownGrant(AllowanceGrantID)
    case duplicateProgram(UUID)
    case duplicateRuleVersion(UUID)
    case nonProspectiveVersion
    case expiresBeforeGrant
    case cutoffAfterAuditTime
    case futureRestrictedPosting
    case historicalSpendRequiresCorrection
    case insufficientEligibleFunds
    case correctionBeforeSpend
}

public enum AllowanceExpiry: Equatable, Sendable {
    /// Number of eligible calendar days, including the grant date.
    case afterLocalDays(Int)
    /// The supplied date is spendable through its local end.
    case afterLastSpendDate(FinancialDate)
}

public struct AllowanceRuleVersion: Sendable {
    public let id: UUID
    public let effectiveFrom: Date
    public let amount: Money
    public let calendar: FinancialCalendar
    public let grantDates: Set<FinancialDate>
    public let expiry: AllowanceExpiry
    let grantWindows: [FinancialDate: FinancialPeriod]

    /// The caller supplies the grant calendar. Holidays, eligible weekdays, and
    /// any provider exceptions are reflected in these dates by the policy owner.
    public init(
        id: UUID, effectiveFrom: Date, amount: Money, calendar: FinancialCalendar,
        grantDates: Set<FinancialDate>, expiry: AllowanceExpiry
    ) throws {
        guard effectiveFrom.timeIntervalSinceReferenceDate.isFinite else { throw FinancialCalendarError.invalidDate }
        guard amount.minorUnits > 0 else { throw LedgerError.nonPositiveAmount }
        var windows: [FinancialDate: FinancialPeriod] = [:]
        for date in grantDates {
            let start = try calendar.start(of: date)
            let end: Date
            switch expiry {
            case let .afterLocalDays(days):
                end = try calendar.endOfLocalDay(startingOn: date, afterLocalDays: days)
            case let .afterLastSpendDate(lastDate):
                end = try calendar.endOfLocalDay(startingOn: lastDate)
            }
            guard start < end else { throw AllowanceError.expiresBeforeGrant }
            windows[date] = try FinancialPeriod(start: start, end: end)
        }
        // Validate the policy even when a version has no scheduled dates.
        if case let .afterLocalDays(days) = expiry, days <= 0 { throw FinancialCalendarError.invalidPeriod }

        self.id = id
        self.effectiveFrom = effectiveFrom
        self.amount = amount
        self.calendar = calendar
        self.grantDates = grantDates
        self.expiry = expiry
        self.grantWindows = windows
    }
}

public struct AllowanceProgram: Sendable {
    public let id: UUID
    public let accountID: UUID
    public private(set) var versions: [AllowanceRuleVersion]

    public init(id: UUID, accountID: UUID, initialVersion: AllowanceRuleVersion) {
        self.id = id
        self.accountID = accountID
        versions = [initialVersion]
    }

    mutating func addVersion(_ version: AllowanceRuleVersion, recordedAt: Date) throws(AllowanceError) {
        guard recordedAt.timeIntervalSinceReferenceDate.isFinite,
              version.effectiveFrom >= recordedAt,
              versions.last.map({ $0.effectiveFrom < version.effectiveFrom }) == true else {
            throw .nonProspectiveVersion
        }
        guard !versions.contains(where: { $0.id == version.id }) else { throw .duplicateRuleVersion(version.id) }
        versions.append(version)
    }

    func scheduledGrants(through cutoff: Date) -> [AllowanceGrant] {
        let effectiveVersions = versions.prefix { $0.effectiveFrom <= cutoff }
        let allDates = Set(effectiveVersions.flatMap { $0.grantDates })
        return allDates.compactMap { date in
            var pending: AllowanceGrant?
            for version in effectiveVersions {
                if let pending, pending.grantedAt < version.effectiveFrom { return pending }
                guard let window = version.grantWindows[date] else {
                    pending = nil
                    continue
                }
                // A timezone edit must not move a pending grant into the past.
                guard window.start >= version.effectiveFrom else { continue }
                pending = AllowanceGrant(
                    id: AllowanceGrantID(programID: id, date: date), accountID: accountID,
                    ruleVersionID: version.id, amount: version.amount, grantedAt: window.start, expiresAt: window.end
                )
            }
            guard let pending, pending.grantedAt <= cutoff else { return nil }
            return pending
        }
    }
}

public struct AllowanceGrantID: Equatable, Hashable, Sendable {
    public let programID: UUID
    public let date: FinancialDate
}

public struct AllowanceGrant: Equatable, Sendable {
    public let id: AllowanceGrantID
    public let accountID: UUID
    public let ruleVersionID: UUID
    public let amount: Money
    public let grantedAt: Date
    public let expiresAt: Date
    public internal(set) var remaining: Money
    public internal(set) var expiryCommandID: UUID?

    init(id: AllowanceGrantID, accountID: UUID, ruleVersionID: UUID, amount: Money, grantedAt: Date, expiresAt: Date) {
        self.id = id
        self.accountID = accountID
        self.ruleVersionID = ruleVersionID
        self.amount = amount
        self.grantedAt = grantedAt
        self.expiresAt = expiresAt
        remaining = amount
    }

    static func expiresFirst(_ lhs: AllowanceGrant, _ rhs: AllowanceGrant) -> Bool {
        if lhs.expiresAt != rhs.expiresAt { return lhs.expiresAt < rhs.expiresAt }
        if lhs.grantedAt != rhs.grantedAt { return lhs.grantedAt < rhs.grantedAt }
        if lhs.id.programID != rhs.id.programID { return lhs.id.programID.uuidString < rhs.id.programID.uuidString }
        return lhs.id.date.isBefore(rhs.id.date)
    }
}

extension FinancialDate {
    fileprivate func isBefore(_ other: FinancialDate) -> Bool {
        if month.index != other.month.index { return month.index < other.month.index }
        return day < other.day
    }
}

public struct RestrictedSpend: Equatable, Sendable {
    public let accountID: UUID
    public let amount: Money
    public let effectiveAt: Date

    public init(accountID: UUID, amount: Money, effectiveAt: Date) {
        self.accountID = accountID
        self.amount = amount
        self.effectiveAt = effectiveAt
    }
}

public struct AllowanceAllocation: Equatable, Sendable {
    public let grantID: AllowanceGrantID
    public let amount: Money
}

public struct RestrictedSpendReceipt: Equatable, Sendable {
    public let spend: RestrictedSpend
    public let entry: LedgerEntry
    public let allocations: [AllowanceAllocation]
}

enum AllowanceEvent {
    case grant(AllowanceGrant)
    case expiry(AllowanceGrant)

    var grant: AllowanceGrant {
        switch self {
        case let .grant(grant), let .expiry(grant): grant
        }
    }

    var date: Date {
        switch self {
        case let .grant(grant): grant.grantedAt
        case let .expiry(grant): grant.expiresAt
        }
    }

    static func comesFirst(_ lhs: Self, _ rhs: Self) -> Bool {
        if lhs.date != rhs.date { return lhs.date < rhs.date }
        switch (lhs, rhs) {
        case (.expiry, .grant): return true
        case (.grant, .expiry): return false
        default: return AllowanceGrant.expiresFirst(lhs.grant, rhs.grant)
        }
    }
}
