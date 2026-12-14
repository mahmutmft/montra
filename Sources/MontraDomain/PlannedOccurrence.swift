import struct Foundation.Date
import struct Foundation.UUID

public enum PlanError: Error, Equatable, Sendable {
    case invalidTerms
    case duplicateRecurringPlan(UUID)
    case unknownRecurringPlan(UUID)
    case occurrenceConflict(PlannedOccurrence.ID)
    case unknownOccurrence(PlannedOccurrence.ID)
    case overConfirmation(PlannedOccurrence.ID)
    case invalidHistoricalConfirmation(PlannedOccurrence.ID)
    case futureConfirmation
    case missingAttribution
    case correctionBeforeConfirmation
    case calendar(FinancialCalendarError)
}

public struct PlanTerms: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case expectedIncome
        case payment
        case subscription
    }

    public let kind: Kind
    public let label: String
    public let amount: Money

    public init(kind: Kind, label: String, amount: Money) throws(PlanError) {
        guard label.hasNonWhitespaceContent, amount.minorUnits > 0 else { throw .invalidTerms }
        self.kind = kind
        self.label = label
        self.amount = amount
    }
}

public struct PlannedOccurrence: Equatable, Sendable {
    public enum ID: Equatable, Hashable, Sendable {
        case oneTime(UUID)
        case monthly(MonthlyOccurrence.ID)
    }

    public let id: ID
    public let terms: PlanTerms
    public let dueAt: Date
    public let sourceVersionID: UUID?
}

public struct PlannedPosition: Equatable, Sendable {
    public let occurrence: PlannedOccurrence
    public let plannedAt: Date
    public internal(set) var remaining: Money
}

public struct RecurringPlan: Sendable {
    public private(set) var schedule: MonthlySchedule
    private var termsByVersion: [UUID: PlanTerms]

    public init(id: UUID, anchor: FinancialMonth, initialRule: MonthlyRuleVersion, terms: PlanTerms) {
        schedule = MonthlySchedule(id: id, anchor: anchor, initialVersion: initialRule)
        termsByVersion = [initialRule.id: terms]
    }

    public func terms(for versionID: UUID) -> PlanTerms? {
        termsByVersion[versionID]
    }

    mutating func addVersion(
        _ rule: MonthlyRuleVersion, terms: PlanTerms, recordedAt: Date
    ) throws(FinancialCalendarError) {
        try schedule.addVersion(rule, recordedAt: recordedAt)
        termsByVersion[rule.id] = terms
    }

    func occurrences(in window: FinancialPeriod) throws(FinancialCalendarError) -> [PlannedOccurrence] {
        var result: [PlannedOccurrence] = []
        for slot in try schedule.occurrences(in: window) {
            guard let terms = termsByVersion[slot.versionID] else { throw .invalidRecurrence }
            result.append(PlannedOccurrence(
                id: .monthly(slot.id), terms: terms, dueAt: slot.dueAt, sourceVersionID: slot.versionID
            ))
        }
        return result
    }
}

public struct PlanConfirmation: Equatable, Sendable {
    public let occurrenceID: PlannedOccurrence.ID
    public let accountID: UUID
    public let amount: Money
    public let attribution: String

    public init(occurrenceID: PlannedOccurrence.ID, accountID: UUID, amount: Money, attribution: String) {
        self.occurrenceID = occurrenceID
        self.accountID = accountID
        self.amount = amount
        self.attribution = attribution
    }
}

public struct PlanConfirmationReceipt: Equatable, Sendable {
    public let confirmation: PlanConfirmation
    public let entry: LedgerEntry
    /// The remaining amount after recording the confirmation.
    public let remainingAfter: Money
}
