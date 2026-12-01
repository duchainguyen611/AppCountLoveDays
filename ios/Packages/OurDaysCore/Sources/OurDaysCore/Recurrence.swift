import Foundation

/// Recurrence of a calendar event (birthday, anniversary, monthly anniversary, one-off).
public enum Recurrence: String, Codable, Sendable, CaseIterable {
    case none
    case monthly
    case yearly

    /// Next occurrence of an event anchored on `base`, on or after `from`.
    ///
    /// Dates that do not exist in a given month are clamped to its last day:
    /// Feb 29 → Feb 28 in non-leap years; the 31st → 30th/28th/29th. The anchor
    /// day is always taken from `base`, so a 31st event returns to the 31st in long months.
    /// Returns `nil` for a non-recurring event that is already in the past.
    public func nextOccurrence(of base: LocalDate, onOrAfter from: LocalDate) -> LocalDate? {
        switch self {
        case .none:
            return base >= from ? base : nil
        case .yearly:
            if base >= from { return base }
            var years = from.year - base.year
            while base.adding(years: years) < from { years += 1 }
            return base.adding(years: years)
        case .monthly:
            if base >= from { return base }
            var months = (from.year - base.year) * 12 + (from.month - base.month)
            while base.adding(months: months) < from { months += 1 }
            return base.adding(months: months)
        }
    }
}

/// Reminder offsets supported in V1 (spec §5.6).
public enum ReminderOffset: Int, Codable, Sendable, CaseIterable {
    case sameDay = 0
    case oneDayBefore = 1
    case oneWeekBefore = 7

    public func reminderDate(for occurrence: LocalDate) -> LocalDate {
        occurrence.adding(days: -rawValue)
    }
}
