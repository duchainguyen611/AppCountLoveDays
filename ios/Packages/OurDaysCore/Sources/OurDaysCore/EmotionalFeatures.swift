import Foundation

// MARK: Milestone rewards (spec §7 Rewards) — no virtual currency, unlocked by days together.

public enum Badge: String, CaseIterable, Sendable {
    case firstStep, sweetMonth, loveBloom, together, firstYear, timeless

    public var requiredDays: Int {
        switch self {
        case .firstStep: 7
        case .sweetMonth: 30
        case .loveBloom: 100
        case .together: 200
        case .firstYear: 365
        case .timeless: 1000
        }
    }
}

public struct BadgeStatus: Hashable, Sendable {
    public let badge: Badge
    public let isUnlocked: Bool
    /// Date it was (or will be) unlocked: start + requiredDays (elapsed-days convention).
    public let unlockDate: LocalDate
    public let daysRemaining: Int
}

public enum RewardCatalog {
    public static func statuses(startDate: LocalDate, today: LocalDate) -> [BadgeStatus] {
        let elapsed = max(0, startDate.days(until: today))
        return Badge.allCases.map { badge in
            BadgeStatus(
                badge: badge,
                isUnlocked: elapsed >= badge.requiredDays,
                unlockDate: startDate.adding(days: badge.requiredDays),
                daysRemaining: max(0, badge.requiredDays - elapsed)
            )
        }
    }
}

// MARK: Special Mode (spec §7)

public enum SpecialOccasion: Hashable, Sendable {
    case anniversary(years: Int)
    case birthday(name: String)
    case valentine
    case christmas
}

public enum SpecialOccasionDetector {
    /// Most personal occasion wins: anniversary, then birthday, then holidays.
    public static func occasion(on today: LocalDate, startDate: LocalDate, birthdays: [(name: String, date: LocalDate)]) -> SpecialOccasion? {
        if today > startDate, Recurrence.yearly.nextOccurrence(of: startDate, onOrAfter: today) == today {
            return .anniversary(years: today.year - startDate.year)
        }
        for b in birthdays where Recurrence.yearly.nextOccurrence(of: b.date, onOrAfter: today) == today {
            return .birthday(name: b.name)
        }
        if today.month == 2 && today.day == 14 { return .valentine }
        if today.month == 12 && (today.day == 24 || today.day == 25) { return .christmas }
        return nil
    }
}

// MARK: Year Together (spec §7) — computed from real data only, no tracking.

public struct YearItem: Sendable {
    public let date: LocalDate
    public let mediaCount: Int
    public let place: String?

    public init(date: LocalDate, mediaCount: Int, place: String?) {
        self.date = date
        self.mediaCount = mediaCount
        self.place = place
    }
}

public struct YearSummary: Equatable, Sendable {
    public let year: Int
    public let daysTogetherThisYear: Int
    public let memories: Int
    public let photos: Int
    public let goalsCompleted: Int
    /// Distinct user-typed places, most frequent first.
    public let places: [String]
    /// Month (1–12) with the most memories, nil if none.
    public let busiestMonth: Int?
}

public enum YearTogether {
    public static func summary(year: Int, startDate: LocalDate, today: LocalDate, memories: [YearItem], goalsCompletedOn: [LocalDate]) -> YearSummary {
        let yearStart = LocalDate(year: year, month: 1, day: 1)!
        let yearEnd = LocalDate(year: year, month: 12, day: 31)!
        let from = max(yearStart, startDate)
        let to = min(yearEnd, today)
        let days = from <= to ? from.days(until: to) + 1 : 0

        let inYear = memories.filter { $0.date.year == year }
        var placeCounts: [String: Int] = [:]
        var monthCounts: [Int: Int] = [:]
        for item in inYear {
            monthCounts[item.date.month, default: 0] += 1
            if let place = item.place?.trimmingCharacters(in: .whitespacesAndNewlines), !place.isEmpty {
                placeCounts[place, default: 0] += 1
            }
        }
        let busiest = monthCounts.max { a, b in a.value == b.value ? a.key > b.key : a.value < b.value }?.key
        let places = placeCounts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.map(\.key)
        return YearSummary(
            year: year,
            daysTogetherThisYear: days,
            memories: inYear.count,
            photos: inYear.reduce(0) { $0 + $1.mediaCount },
            goalsCompleted: goalsCompletedOn.filter { $0.year == year }.count,
            places: places,
            busiestMonth: busiest
        )
    }
}
