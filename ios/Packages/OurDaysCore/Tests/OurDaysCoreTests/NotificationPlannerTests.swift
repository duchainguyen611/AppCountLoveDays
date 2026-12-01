import XCTest
@testable import OurDaysCore

private func d(_ s: String) -> LocalDate { LocalDate(isoString: s)! }

final class NotificationPlannerTests: XCTestCase {
    private let planner = NotificationPlanner()
    private let start = d("2026-05-30")

    func testDailyMorningAndNightUseStableIdsAndRepeat() {
        let plan = planner.plan(preferences: NotificationPreferences(), today: d("2026-12-01"), nowTime: DailyTime(hour: 12, minute: 0), relationshipStart: nil, events: [])
        XCTAssertEqual(plan.map(\.id), ["daily.morning", "daily.night"])
        XCTAssertTrue(plan.allSatisfy(\.repeatsDaily))
        XCTAssertEqual(plan[0].time, DailyTime(hour: 7, minute: 0))
        XCTAssertEqual(plan[1].time, DailyTime(hour: 22, minute: 30))
    }

    func testDisablingOneDoesNotAffectTheOther() {
        var p = NotificationPreferences()
        p.morningEnabled = false
        p.night = DailyTime(hour: 23, minute: 15)
        let plan = planner.plan(preferences: p, today: d("2026-12-01"), nowTime: DailyTime(hour: 0, minute: 0), relationshipStart: nil, events: [])
        XCTAssertEqual(plan.map(\.id), ["daily.night"])
        XCTAssertEqual(plan[0].time, DailyTime(hour: 23, minute: 15))
    }

    func testMilestonesWithinHorizon() {
        let plan = planner.plan(preferences: NotificationPreferences(), today: d("2026-12-01"), nowTime: DailyTime(hour: 12, minute: 0), relationshipStart: start, events: [])
        let m = plan.first { $0.id == "milestone.days.200" }
        XCTAssertEqual(m?.date, d("2026-12-16"))
        XCTAssertEqual(m?.time, DailyTime.defaultMilestone)
        // First anniversary (2027-05-30) is outside the 60-day window.
        XCTAssertNil(plan.first { $0.id.hasPrefix("milestone.anniversary") })
    }

    func testEventRemindersAndPastSkipped() {
        let events = [
            PlannableEvent(id: "xmas", title: "Giáng sinh", date: d("2026-12-24"), recurrence: .none, reminder: .oneDayBefore),
            PlannableEvent(id: "month", title: "Kỷ niệm tháng", date: d("2026-05-30"), recurrence: .monthly, reminder: .sameDay),
            PlannableEvent(id: "noReminder", title: "x", date: d("2026-12-10"), recurrence: .none, reminder: nil),
            PlannableEvent(id: "today", title: "Hôm nay", date: d("2026-12-01"), recurrence: .none, reminder: .sameDay),
        ]
        let plan = planner.plan(preferences: NotificationPreferences(), today: d("2026-12-01"), nowTime: DailyTime(hour: 12, minute: 0), relationshipStart: start, events: events)
        let ids = Set(plan.map(\.id))
        XCTAssertTrue(ids.contains("event.xmas.2026-12-24"))
        XCTAssertEqual(plan.first { $0.id == "event.xmas.2026-12-24" }?.date, d("2026-12-23"))
        XCTAssertTrue(ids.contains("event.month.2026-12-30"))
        XCTAssertTrue(ids.contains("event.month.2027-01-30"))
        XCTAssertFalse(ids.contains { $0.hasPrefix("event.noReminder") })
        XCTAssertFalse(ids.contains("event.today.2026-12-01"), "08:00 today already passed at 12:00")
    }

    func testOneOffsAreSortedAndCappedButDailyKept() {
        let events = (1...100).map { i in
            PlannableEvent(id: "e\(i)", title: "E", date: d("2026-12-02").adding(days: i % 50), recurrence: .none, reminder: .sameDay)
        }
        let plan = NotificationPlanner(limit: 10).plan(preferences: NotificationPreferences(), today: d("2026-12-01"), nowTime: DailyTime(hour: 0, minute: 0), relationshipStart: nil, events: events)
        XCTAssertEqual(plan.count, 10)
        XCTAssertEqual(Array(plan.prefix(2)).map(\.id), ["daily.morning", "daily.night"])
        let dates = plan.dropFirst(2).compactMap(\.date)
        XCTAssertEqual(dates, dates.sorted())
    }

    func testDailyTimeNormalizes() {
        XCTAssertEqual(DailyTime(minutesSinceMidnight: 1350), DailyTime(hour: 22, minute: 30))
        XCTAssertEqual(DailyTime(minutesSinceMidnight: -60), DailyTime(hour: 23, minute: 0))
        XCTAssertEqual(DailyTime(hour: 30, minute: 99), DailyTime(hour: 23, minute: 59))
    }
}
