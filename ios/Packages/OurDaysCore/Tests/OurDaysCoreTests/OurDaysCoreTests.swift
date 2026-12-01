import XCTest
@testable import OurDaysCore

private func d(_ s: String) -> LocalDate { LocalDate(isoString: s)! }
private let hcm = TimeZone(identifier: "Asia/Ho_Chi_Minh")!

final class LocalDateTests: XCTestCase {
    func testParsingIsStrict() {
        XCTAssertEqual(LocalDate(isoString: "2026-05-30")?.isoString, "2026-05-30")
        XCTAssertNil(LocalDate(isoString: "2026-5-30"))
        XCTAssertNil(LocalDate(isoString: "2026-02-30"))
        XCTAssertNil(LocalDate(isoString: "2025-02-29"))
        XCTAssertNotNil(LocalDate(isoString: "2024-02-29"))
        XCTAssertNil(LocalDate(isoString: "abcd-ef-gh"))
    }

    func testLeapYears() {
        XCTAssertTrue(LocalDate.isLeapYear(2024))
        XCTAssertTrue(LocalDate.isLeapYear(2000))
        XCTAssertFalse(LocalDate.isLeapYear(1900))
        XCTAssertFalse(LocalDate.isLeapYear(2026))
    }

    func testJulianRoundTripAcrossYears() {
        var date = d("2023-12-25")
        for _ in 0..<1500 {
            let next = date.adding(days: 1)
            XCTAssertEqual(date.days(until: next), 1)
            XCTAssertEqual(LocalDate(isoString: next.isoString), next)
            date = next
        }
    }

    func testAddingMonthsClampsToMonthEnd() {
        XCTAssertEqual(d("2026-01-31").adding(months: 1), d("2026-02-28"))
        XCTAssertEqual(d("2024-01-31").adding(months: 1), d("2024-02-29"))
        XCTAssertEqual(d("2024-02-29").adding(years: 1), d("2025-02-28"))
        XCTAssertEqual(d("2024-02-29").adding(years: 4), d("2028-02-29"))
        XCTAssertEqual(d("2026-12-15").adding(months: 1), d("2027-01-15"))
    }

    func testIsoWeekday() {
        XCTAssertEqual(d("2026-12-01").isoWeekday, 2) // Tuesday
        XCTAssertEqual(d("2026-11-30").isoWeekday, 1) // Monday
        XCTAssertEqual(d("2026-12-06").isoWeekday, 7) // Sunday
    }

    func testCodableUsesIsoString() throws {
        let data = try JSONEncoder().encode([d("2026-05-30")])
        XCTAssertEqual(String(data: data, encoding: .utf8), "[\"2026-05-30\"]")
        XCTAssertEqual(try JSONDecoder().decode([LocalDate].self, from: data), [d("2026-05-30")])
        XCTAssertThrowsError(try JSONDecoder().decode([LocalDate].self, from: Data("[\"2026-02-31\"]".utf8)))
    }

    func testDateInTimeZone() {
        // 2026-11-30T18:30:00Z is already Dec 1 in Ho Chi Minh (UTC+7) but still Nov 30 in UTC.
        let instant = Date(timeIntervalSince1970: 1_796_063_400)
        XCTAssertEqual(LocalDate(instant, in: hcm), d("2026-12-01"))
        XCTAssertEqual(LocalDate(instant, in: TimeZone(identifier: "UTC")!), d("2026-11-30"))
    }
}

final class LoveCounterTests: XCTestCase {
    private let counter = LoveCounter(startDate: d("2026-05-30"), timeZone: hcm)

    func testSpecExampleElapsedDays() throws {
        XCTAssertEqual(try counter.elapsedDays(on: d("2026-12-01")), 185)
        XCTAssertEqual(try counter.elapsedDays(on: d("2026-05-30")), 0)
    }

    func testSpecExampleBreakdown() throws {
        XCTAssertEqual(try counter.breakdown(on: d("2026-12-01")), TogetherBreakdown(years: 0, months: 6, days: 1))
        XCTAssertEqual(try counter.breakdown(on: d("2027-05-30")), TogetherBreakdown(years: 1, months: 0, days: 0))
        XCTAssertEqual(try counter.breakdown(on: d("2027-05-29")), TogetherBreakdown(years: 0, months: 11, days: 29))
    }

    func testBreakdownFromMonthEnd() throws {
        let c = LoveCounter(startDate: d("2026-01-31"), timeZone: hcm)
        XCTAssertEqual(try c.breakdown(on: d("2026-02-28")), TogetherBreakdown(years: 0, months: 1, days: 0))
        XCTAssertEqual(try c.breakdown(on: d("2026-03-30")), TogetherBreakdown(years: 0, months: 1, days: 30))
        XCTAssertEqual(try c.breakdown(on: d("2026-03-31")), TogetherBreakdown(years: 0, months: 2, days: 0))
    }

    func testFutureStartDateIsRejected() {
        XCTAssertThrowsError(try counter.elapsedDays(on: d("2026-05-28"))) { error in
            XCTAssertEqual(error as? LoveCounterError, .startDateInFuture(daysUntilStart: 2))
        }
    }

    func testTodayUsesCoupleTimeZoneNotDevice() throws {
        let instant = Date(timeIntervalSince1970: 1_796_063_400) // 2026-11-30T18:30Z
        XCTAssertEqual(try counter.elapsedDays(at: instant), 185)
        let utcCounter = LoveCounter(startDate: d("2026-05-30"), timeZone: TimeZone(identifier: "UTC")!)
        XCTAssertEqual(try utcCounter.elapsedDays(at: instant), 184)
    }

    func testDSTDoesNotSkipOrRepeatDays() throws {
        // America/New_York switches DST on 2026-03-08 and 2026-11-01.
        let ny = TimeZone(identifier: "America/New_York")!
        let c = LoveCounter(startDate: d("2026-03-07"), timeZone: ny)
        XCTAssertEqual(try c.elapsedDays(on: d("2026-03-09")), 2)
        XCTAssertEqual(try c.elapsedDays(on: d("2026-11-02")), 240)
    }
}

final class MilestoneTests: XCTestCase {
    private let calc = MilestoneCalculator(startDate: d("2026-05-30"))

    func testSpec200Days() {
        let next = calc.nextDayMilestone(onOrAfter: d("2026-12-01"))
        XCTAssertEqual(next.milestone.kind, .days(200))
        XCTAssertEqual(next.milestone.date, d("2026-12-16"))
        XCTAssertEqual(next.daysRemaining, 15)
    }

    func testMilestoneTodayHasZeroRemaining() {
        let next = calc.nextDayMilestone(onOrAfter: d("2026-12-16"))
        XCTAssertEqual(next.milestone.kind, .days(200))
        XCTAssertEqual(next.daysRemaining, 0)
    }

    func testFirstAnniversaryIsCalendarYear() {
        let next = calc.nextAnniversary(onOrAfter: d("2026-12-01"))
        XCTAssertEqual(next.milestone.kind, .anniversary(years: 1))
        XCTAssertEqual(next.milestone.date, d("2027-05-30"))
        XCTAssertEqual(calc.nextAnniversary(onOrAfter: d("2027-05-31")).milestone.kind, .anniversary(years: 2))
    }

    func testLeapDayAnniversary() {
        let c = MilestoneCalculator(startDate: d("2024-02-29"))
        XCTAssertEqual(c.nextAnniversary(onOrAfter: d("2025-01-01")).milestone.date, d("2025-02-28"))
        XCTAssertEqual(c.nextAnniversary(onOrAfter: d("2027-03-01")).milestone.date, d("2028-02-29"))
    }

    func testDayMilestoneRule() {
        XCTAssertTrue(MilestoneCalculator.isDayMilestone(100))
        XCTAssertTrue(MilestoneCalculator.isDayMilestone(1000))
        XCTAssertFalse(MilestoneCalculator.isDayMilestone(1100))
        XCTAssertTrue(MilestoneCalculator.isDayMilestone(1500))
        XCTAssertFalse(MilestoneCalculator.isDayMilestone(0))
    }

    func testUpcomingSortedByDate() {
        let list = calc.upcoming(onOrAfter: d("2026-12-01"))
        XCTAssertEqual(list.map(\.milestone.kind), [.days(200), .anniversary(years: 1)])
    }
}

final class RecurrenceTests: XCTestCase {
    func testYearlyBirthday() {
        XCTAssertEqual(Recurrence.yearly.nextOccurrence(of: d("1999-03-10"), onOrAfter: d("2026-12-01")), d("2027-03-10"))
        XCTAssertEqual(Recurrence.yearly.nextOccurrence(of: d("1999-12-01"), onOrAfter: d("2026-12-01")), d("2026-12-01"))
    }

    func testYearlyLeapDay() {
        XCTAssertEqual(Recurrence.yearly.nextOccurrence(of: d("2000-02-29"), onOrAfter: d("2026-12-01")), d("2027-02-28"))
        XCTAssertEqual(Recurrence.yearly.nextOccurrence(of: d("2000-02-29"), onOrAfter: d("2027-12-01")), d("2028-02-29"))
    }

    func testMonthlyKeepsAnchorDay() {
        let base = d("2026-01-31")
        XCTAssertEqual(Recurrence.monthly.nextOccurrence(of: base, onOrAfter: d("2026-02-01")), d("2026-02-28"))
        XCTAssertEqual(Recurrence.monthly.nextOccurrence(of: base, onOrAfter: d("2026-03-01")), d("2026-03-31"))
        XCTAssertEqual(Recurrence.monthly.nextOccurrence(of: base, onOrAfter: d("2026-04-01")), d("2026-04-30"))
    }

    func testNonRecurring() {
        XCTAssertEqual(Recurrence.none.nextOccurrence(of: d("2026-12-24"), onOrAfter: d("2026-12-01")), d("2026-12-24"))
        XCTAssertNil(Recurrence.none.nextOccurrence(of: d("2026-11-24"), onOrAfter: d("2026-12-01")))
    }

    func testReminderOffsets() {
        XCTAssertEqual(ReminderOffset.oneWeekBefore.reminderDate(for: d("2027-01-03")), d("2026-12-27"))
        XCTAssertEqual(ReminderOffset.oneDayBefore.reminderDate(for: d("2027-03-01")), d("2027-02-28"))
    }
}

final class GoalProgressTests: XCTestCase {
    func testEmptyHasNoFraction() {
        let p = GoalProgress(isDoneFlags: [Bool]())
        XCTAssertTrue(p.isEmpty)
        XCTAssertNil(p.fraction)
    }

    func testFraction() {
        let p = GoalProgress(isDoneFlags: [true, false, true, false])
        XCTAssertEqual(p, GoalProgress(completed: 2, total: 4))
        XCTAssertEqual(p.fraction, 0.5)
    }
}
