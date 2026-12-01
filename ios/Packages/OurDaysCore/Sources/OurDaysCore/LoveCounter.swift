import Foundation

/// Calendar breakdown of the time together, e.g. "6 tháng 1 ngày".
public struct TogetherBreakdown: Equatable, Sendable {
    public let years: Int
    public let months: Int
    public let days: Int

    public init(years: Int, months: Int, days: Int) {
        self.years = years
        self.months = months
        self.days = days
    }
}

public enum LoveCounterError: Error, Equatable, Sendable {
    /// The relationship start date is after "today" in the couple's timezone.
    case startDateInFuture(daysUntilStart: Int)
}

/// Single source of truth for the day counter used by Home, widgets and milestones.
///
/// Convention (spec §5.3): **elapsed days** — the start date itself is day 0.
/// Example: start 2026-05-30, today 2026-12-01 → 185 days, "6 tháng 1 ngày".
/// "Today" is evaluated in the couple's shared timezone, not the device timezone.
public struct LoveCounter: Sendable {
    public let startDate: LocalDate
    public let timeZone: TimeZone

    public init(startDate: LocalDate, timeZone: TimeZone) {
        self.startDate = startDate
        self.timeZone = timeZone
    }

    public func today(at now: Date) -> LocalDate {
        LocalDate(now, in: timeZone)
    }

    /// Elapsed days (start date = 0).
    public func elapsedDays(at now: Date) throws -> Int {
        try elapsedDays(on: today(at: now))
    }

    public func elapsedDays(on today: LocalDate) throws -> Int {
        let days = startDate.days(until: today)
        if days < 0 { throw LoveCounterError.startDateInFuture(daysUntilStart: -days) }
        return days
    }

    /// Years / months / days, using month arithmetic that clamps to month end
    /// (consistent with `LocalDate.adding(months:)` and anniversaries).
    public func breakdown(on today: LocalDate) throws -> TogetherBreakdown {
        _ = try elapsedDays(on: today)
        var months = (today.year - startDate.year) * 12 + (today.month - startDate.month)
        while months > 0 && startDate.adding(months: months) > today { months -= 1 }
        let anchor = startDate.adding(months: months)
        return TogetherBreakdown(years: months / 12, months: months % 12, days: anchor.days(until: today))
    }
}
