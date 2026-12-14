import struct Foundation.Date
import struct Foundation.UUID
import MontraDomain
import Testing

private func month(_ year: Int, _ number: Int) throws -> FinancialMonth {
    try FinancialMonth(year: year, month: number)
}

private func instant(_ year: Int, _ number: Int, _ day: Int, hour: Int = 0) throws -> Date {
    let calendar = try FinancialCalendar(timeZoneIdentifier: "UTC")
    let start = try calendar.start(of: FinancialDate(month: month(year, number), day: day))
    return start.addingTimeInterval(Double(hour * 3_600))
}

private func calendarRule(_ calendar: FinancialCalendar, effective: Date, day: Int = 31,
                          interval: Int = 1, id: UUID = UUID()) throws -> MonthlyRuleVersion {
    try MonthlyRuleVersion(id: id, effectiveFrom: effective, calendar: calendar,
                           dayOfMonth: day, intervalMonths: interval)
}

@Test(arguments: [1900, 2000, 2023, 2024])
func gregorianFebruaryUsesCenturyAndLeapYearRules(year: Int) throws {
    let february = try month(year, 2)
    let leap = year == 2000 || year == 2024
    #expect(february.days == (leap ? 29 : 28))
    if leap {
        let leapDay = try FinancialDate(month: february, day: 29)
        let calendar = try FinancialCalendar(timeZoneIdentifier: "UTC")
        #expect(try calendar.localDate(at: calendar.start(of: leapDay)) == leapDay)
    } else {
        #expect(throws: FinancialCalendarError.invalidDate) { try FinancialDate(month: february, day: 29) }
    }
}

@Test(arguments: [2023, 2024])
func endOfMonthClampingNeverMovesTheJanuaryAnchor(year: Int) throws {
    let calendar = try FinancialCalendar(timeZoneIdentifier: "UTC")
    let start = try instant(year - 1, 12, 1)
    let end = try instant(year, 5, 1)
    let schedule = MonthlySchedule(id: UUID(), anchor: try month(year - 1, 12),
                                   initialVersion: try calendarRule(calendar, effective: start))
    let result = try schedule.occurrences(in: FinancialPeriod(start: start, end: end))
    #expect(result.map(\.id.month.month) == [12, 1, 2, 3, 4])
    #expect(result.map(\.localDate.day) == [31, 31, year == 2024 ? 29 : 28, 31, 30])
}

@Test func multiMonthCadenceSkipsMonthsWithoutRestartingAtCatchUp() throws {
    let start = try instant(2024, 1, 1)
    let calendar = try FinancialCalendar(timeZoneIdentifier: "UTC")
    let schedule = MonthlySchedule(id: UUID(), anchor: try month(2024, 1),
                                   initialVersion: try calendarRule(calendar, effective: start, interval: 2))
    let full = try schedule.occurrences(in: FinancialPeriod(start: start, end: instant(2024, 8, 1)))
    let late = try schedule.occurrences(in: FinancialPeriod(start: instant(2024, 4, 12), end: instant(2024, 8, 1)))
    #expect(full.map(\.id.month.month) == [1, 3, 5, 7])
    #expect(late == Array(full.suffix(2)))
}

@Test func overlappingCatchUpReturnsStableIDsAndExcludesItsEnd() throws {
    let start = try instant(2024, 1, 1)
    let boundary = try instant(2024, 3, 15)
    let end = try instant(2024, 6, 1)
    let calendar = try FinancialCalendar(timeZoneIdentifier: "UTC")
    let id = UUID()
    let version = try calendarRule(calendar, effective: start, day: 15)
    let schedule = MonthlySchedule(id: id, anchor: try month(2024, 1), initialVersion: version)
    let whole = try schedule.occurrences(in: FinancialPeriod(start: start, end: end))
    let left = try schedule.occurrences(in: FinancialPeriod(start: start, end: boundary))
    let right = try schedule.occurrences(in: FinancialPeriod(start: boundary, end: end))
    let overlapping = try schedule.occurrences(in: FinancialPeriod(start: instant(2024, 2, 1), end: end))
    let rebuilt = MonthlySchedule(id: id, anchor: try month(2024, 1), initialVersion: version)
    #expect(whole == left + right)
    #expect(left.count == 2)
    #expect(right.first?.dueAt == boundary)
    #expect(overlapping == Array(whole.dropFirst()))
    #expect(Set(whole.map(\.id)).count == whole.count)
    #expect(try rebuilt.occurrences(in: FinancialPeriod(start: start, end: end)) == whole)
    #expect(try schedule.occurrences(in: FinancialPeriod(start: boundary, end: boundary)).isEmpty)
}

@Test func skopjeDstShiftsMonthCutoffsAndOccurrenceInstants() throws {
    let calendar = try FinancialCalendar()
    #expect(calendar.timeZoneIdentifier == "Europe/Skopje")
    let march = try calendar.monthPeriod(containing: instant(2024, 3, 15))
    let october = try calendar.monthPeriod(containing: instant(2024, 10, 15))
    #expect(try march.start == instant(2024, 2, 29, hour: 23))
    #expect(try march.end == instant(2024, 3, 31, hour: 22))
    #expect(march.end.timeIntervalSince(march.start) / 3_600 == 743)
    #expect(october.end.timeIntervalSince(october.start) / 3_600 == 745)
    #expect(march.contains(march.start))
    #expect(!march.contains(march.end))
    #expect(try calendar.monthPeriod(containing: march.end).start == march.end)

    let start = try instant(2024, 3, 1)
    let schedule = MonthlySchedule(id: UUID(), anchor: try month(2024, 3),
                                   initialVersion: try calendarRule(calendar, effective: start))
    let occurrences = try schedule.occurrences(in: FinancialPeriod(start: start, end: instant(2024, 5, 1)))
    #expect(try occurrences.map(\.dueAt) == [
        instant(2024, 3, 30, hour: 23),
        instant(2024, 4, 29, hour: 22),
    ])
}

@Test func timezoneChangeCannotDuplicateAnAlreadyDueSlotAcrossWindows() throws {
    let utc = try FinancialCalendar(timeZoneIdentifier: "UTC")
    let eastern = try FinancialCalendar(timeZoneIdentifier: "America/New_York")
    let start = try instant(2024, 5, 1)
    let switchAt = try instant(2024, 5, 15, hour: 2)
    let end = try instant(2024, 7, 1)
    let old = try calendarRule(utc, effective: start, day: 15)
    let new = try calendarRule(eastern, effective: switchAt, day: 15)
    var schedule = MonthlySchedule(id: UUID(), anchor: try month(2024, 5), initialVersion: old)
    let original = try schedule.occurrences(in: FinancialPeriod(start: start, end: switchAt))
    try schedule.addVersion(new, recordedAt: switchAt)
    let resumed = try schedule.occurrences(in: FinancialPeriod(start: switchAt, end: end))
    let combined = try schedule.occurrences(in: FinancialPeriod(start: start, end: end))
    #expect(combined == original + resumed)
    #expect(combined.map(\.versionID) == [old.id, new.id])
    #expect(try resumed.map(\.dueAt) == [instant(2024, 6, 15, hour: 4)])
    #expect(schedule.versions.map(\.id) == [old.id, new.id])
}

@Test func movingAnUndueSlotIntoThePastKeepsItsPreviousDueDate() throws {
    let utc = try FinancialCalendar(timeZoneIdentifier: "UTC")
    let eastern = try FinancialCalendar(timeZoneIdentifier: "America/New_York")
    let start = try instant(2024, 5, 1)
    let switchAt = try instant(2024, 5, 15, hour: 2)
    let old = try calendarRule(eastern, effective: start, day: 15)
    let new = try calendarRule(utc, effective: switchAt, day: 15)
    var schedule = MonthlySchedule(id: UUID(), anchor: try month(2024, 5), initialVersion: old)
    try schedule.addVersion(new, recordedAt: switchAt)
    let result = try schedule.occurrences(in: FinancialPeriod(start: switchAt, end: instant(2024, 7, 1)))
    #expect(result.map(\.versionID) == [old.id, new.id])
    #expect(try result.map(\.dueAt) == [instant(2024, 5, 15, hour: 4), instant(2024, 6, 15)])
}

@Test func futureDayEditUsesTheNewRuleWithoutChurningTheMonthlyID() throws {
    let calendar = try FinancialCalendar(timeZoneIdentifier: "UTC")
    let start = try instant(2024, 5, 1)
    let switchAt = try instant(2024, 5, 12)
    let old = try calendarRule(calendar, effective: start, day: 15)
    let new = try calendarRule(calendar, effective: switchAt, day: 18)
    var schedule = MonthlySchedule(id: UUID(), anchor: try month(2024, 5), initialVersion: old)
    let window = try FinancialPeriod(start: start, end: instant(2024, 6, 1))
    let previousOccurrences = try schedule.occurrences(in: window)
    let before = try #require(previousOccurrences.first)
    try schedule.addVersion(new, recordedAt: switchAt)
    let revisedOccurrences = try schedule.occurrences(in: window)
    let after = try #require(revisedOccurrences.first)
    #expect(before.id == after.id)
    #expect(after.versionID == new.id)
    #expect(try after.dueAt == instant(2024, 5, 18))
}

@Test func rejectsInvalidDatesRecurrencesAndRetroactiveVersions() throws {
    let calendar = try FinancialCalendar()
    let start = try instant(2024, 1, 1)
    let next = try instant(2024, 2, 1)
    let old = try calendarRule(calendar, effective: start)
    var schedule = MonthlySchedule(id: UUID(), anchor: try month(2024, 1), initialVersion: old)
    #expect(throws: FinancialCalendarError.invalidTimeZone("Not/AZone")) {
        try FinancialCalendar(timeZoneIdentifier: "Not/AZone")
    }
    #expect(throws: FinancialCalendarError.invalidDate) { try month(2024, 13) }
    #expect(throws: FinancialCalendarError.invalidPeriod) { try FinancialPeriod(start: next, end: start) }
    #expect(throws: FinancialCalendarError.invalidRecurrence) { try calendarRule(calendar, effective: start, day: 32) }
    #expect(throws: FinancialCalendarError.invalidRecurrence) { try calendarRule(calendar, effective: start, interval: 0) }
    let past = try calendarRule(calendar, effective: start.addingTimeInterval(1))
    #expect(throws: FinancialCalendarError.nonProspectiveChange) { try schedule.addVersion(past, recordedAt: next) }
    let duplicate = try calendarRule(calendar, effective: next, id: old.id)
    #expect(throws: FinancialCalendarError.duplicateRuleVersion(old.id)) {
        try schedule.addVersion(duplicate, recordedAt: start)
    }
    #expect(schedule.versions.map(\.id) == [old.id])
}

@Test func catchUpKeepsGoingWhenATimezoneSkipsAnEntireCivilDay() throws {
    let calendar = try FinancialCalendar(timeZoneIdentifier: "Pacific/Apia")
    let start = try instant(2011, 11, 1)
    let end = try instant(2012, 2, 1)
    let schedule = MonthlySchedule(id: UUID(), anchor: try month(2011, 11),
                                   initialVersion: try calendarRule(calendar, effective: start, day: 30))
    let missing = try FinancialDate(month: month(2011, 12), day: 30)
    #expect(throws: FinancialCalendarError.invalidDate) { try calendar.start(of: missing) }
    let result = try schedule.occurrences(in: FinancialPeriod(start: start, end: end))
    #expect(result.map(\.id.month.month) == [11, 12, 1])
    #expect(result.map(\.localDate.day) == [30, 31, 30])
}
