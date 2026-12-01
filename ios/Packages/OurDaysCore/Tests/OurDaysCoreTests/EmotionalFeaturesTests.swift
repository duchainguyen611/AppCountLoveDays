import XCTest
@testable import OurDaysCore

private func d(_ s: String) -> LocalDate { LocalDate(isoString: s)! }

final class EmotionalFeaturesTests: XCTestCase {
    func testBadgesFollowElapsedDays() {
        let statuses = RewardCatalog.statuses(startDate: d("2026-05-30"), today: d("2026-12-01"))
        let unlocked = statuses.filter(\.isUnlocked).map(\.badge)
        XCTAssertEqual(unlocked, [.firstStep, .sweetMonth, .loveBloom])
        let together = statuses.first { $0.badge == .together }!
        XCTAssertEqual(together.unlockDate, d("2026-12-16"))
        XCTAssertEqual(together.daysRemaining, 15)
    }

    func testSpecialOccasions() {
        let start = d("2025-05-30")
        XCTAssertEqual(SpecialOccasionDetector.occasion(on: d("2026-05-30"), startDate: start, birthdays: []), .anniversary(years: 1))
        XCTAssertNil(SpecialOccasionDetector.occasion(on: d("2025-05-30"), startDate: start, birthdays: []), "start day is not an anniversary")
        XCTAssertEqual(SpecialOccasionDetector.occasion(on: d("2027-03-10"), startDate: start, birthdays: [("Người ấy", d("2000-03-10"))]), .birthday(name: "Người ấy"))
        XCTAssertEqual(SpecialOccasionDetector.occasion(on: d("2027-02-14"), startDate: start, birthdays: []), .valentine)
        XCTAssertEqual(SpecialOccasionDetector.occasion(on: d("2026-12-25"), startDate: start, birthdays: []), .christmas)
        XCTAssertNil(SpecialOccasionDetector.occasion(on: d("2026-12-01"), startDate: start, birthdays: []))
        // Leap-day anniversary falls on Feb 28 in non-leap years.
        XCTAssertEqual(SpecialOccasionDetector.occasion(on: d("2025-02-28"), startDate: d("2024-02-29"), birthdays: []), .anniversary(years: 1))
    }

    func testYearSummaryUsesRealDataOnly() {
        let items = [
            YearItem(date: d("2026-05-30"), mediaCount: 3, place: "Hồ Tây"),
            YearItem(date: d("2026-09-02"), mediaCount: 12, place: "Đà Lạt"),
            YearItem(date: d("2026-09-20"), mediaCount: 0, place: " Đà Lạt "),
            YearItem(date: d("2025-12-31"), mediaCount: 5, place: nil),
        ]
        let s = YearTogether.summary(year: 2026, startDate: d("2026-05-30"), today: d("2026-12-01"), memories: items, goalsCompletedOn: [d("2026-10-01"), d("2025-01-01")])
        XCTAssertEqual(s.daysTogetherThisYear, 186) // May 30 … Dec 1 inclusive
        XCTAssertEqual(s.memories, 3)
        XCTAssertEqual(s.photos, 15)
        XCTAssertEqual(s.goalsCompleted, 1)
        XCTAssertEqual(s.places, ["Đà Lạt", "Hồ Tây"])
        XCTAssertEqual(s.busiestMonth, 9)
    }
}
