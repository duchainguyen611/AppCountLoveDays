import XCTest
@testable import OurDaysCore

final class WidgetSnapshotTests: XCTestCase {
    private let snapshot = WidgetSnapshot(
        startDate: LocalDate(isoString: "2026-05-30")!, timeZoneIdentifier: "Asia/Ho_Chi_Minh",
        firstName: "Bạn", secondName: "Người ấy", themeID: "ourDays", hideDetails: false,
        upcomingEvents: [.init(title: "Giáng sinh", date: LocalDate(isoString: "2026-12-24")!)]
    )

    func testUsesSameConventionAsHome() {
        let noonICT = Date(timeIntervalSince1970: 1_796_101_200) // 2026-12-01 12:00 ICT
        XCTAssertEqual(snapshot.elapsedDays(at: noonICT), 185)
        XCTAssertEqual(snapshot.nextMilestone(at: noonICT).daysRemaining, 15)
    }

    func testDayBoundariesAreMidnightsInCoupleTimezone() {
        let noonICT = Date(timeIntervalSince1970: 1_796_101_200)
        let boundaries = snapshot.dayBoundaries(after: noonICT, days: 2)
        // 2026-12-02 00:00 ICT = 2026-12-01 17:00 UTC
        XCTAssertEqual(boundaries.first, Date(timeIntervalSince1970: 1_796_144_400))
        XCTAssertEqual(boundaries.count, 2)
        XCTAssertEqual(snapshot.elapsedDays(at: boundaries[0]), 186)
    }

    func testRoundTripAndClear() {
        let defaults = UserDefaults(suiteName: "WidgetSnapshotTests")!
        defaults.removePersistentDomain(forName: "WidgetSnapshotTests")
        WidgetSnapshotStore.save(snapshot, defaults: defaults)
        XCTAssertEqual(WidgetSnapshotStore.load(defaults: defaults), snapshot)
        WidgetSnapshotStore.clear(defaults: defaults)
        XCTAssertNil(WidgetSnapshotStore.load(defaults: defaults))
    }
}
