import Foundation

public enum MilestoneKind: Hashable, Sendable {
    /// N elapsed days (start date = day 0), e.g. 100, 200, 1000.
    case days(Int)
    /// N calendar years since the start date (not N × 365 days).
    case anniversary(years: Int)
}

public struct Milestone: Hashable, Sendable {
    public let kind: MilestoneKind
    public let date: LocalDate
}

public struct UpcomingMilestone: Hashable, Sendable {
    public let milestone: Milestone
    /// 0 means the milestone is today.
    public let daysRemaining: Int
}

/// Computes day-count milestones and yearly anniversaries from the relationship start date.
public struct MilestoneCalculator: Sendable {
    /// Day milestones: every 100 days up to 1000, then every 500 days.
    public static func isDayMilestone(_ n: Int) -> Bool {
        guard n > 0 else { return false }
        return n <= 1000 ? n % 100 == 0 : n % 500 == 0
    }

    public let startDate: LocalDate

    public init(startDate: LocalDate) {
        self.startDate = startDate
    }

    public func date(of kind: MilestoneKind) -> LocalDate {
        switch kind {
        case .days(let n): return startDate.adding(days: n)
        case .anniversary(let years): return startDate.adding(years: years)
        }
    }

    /// Next day-count milestone on or after `today`.
    public func nextDayMilestone(onOrAfter today: LocalDate) -> UpcomingMilestone {
        var n = max(1, startDate.days(until: today))
        while !Self.isDayMilestone(n) { n += 1 }
        return upcoming(.days(n), from: today)
    }

    /// Next yearly anniversary on or after `today`.
    public func nextAnniversary(onOrAfter today: LocalDate) -> UpcomingMilestone {
        var years = max(1, today.year - startDate.year)
        while startDate.adding(years: years) < today { years += 1 }
        return upcoming(.anniversary(years: years), from: today)
    }

    /// Upcoming milestones (day-count and anniversary) sorted by date, nearest first.
    public func upcoming(onOrAfter today: LocalDate, limit: Int = 2) -> [UpcomingMilestone] {
        let candidates = [nextDayMilestone(onOrAfter: today), nextAnniversary(onOrAfter: today)]
        return Array(candidates.sorted { $0.milestone.date < $1.milestone.date }.prefix(limit))
    }

    private func upcoming(_ kind: MilestoneKind, from today: LocalDate) -> UpcomingMilestone {
        let date = date(of: kind)
        return UpcomingMilestone(milestone: Milestone(kind: kind, date: date), daysRemaining: today.days(until: date))
    }
}
