import Foundation

/// Minimal data shared with widgets through the App Group (spec §8): no tokens, no message
/// content — only what a widget displays. Cleared on sign-out / unlink.
public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public struct Event: Codable, Equatable, Sendable {
        public let title: String
        public let date: LocalDate

        public init(title: String, date: LocalDate) {
            self.title = title
            self.date = date
        }
    }

    public let startDate: LocalDate
    public let timeZoneIdentifier: String
    public let firstName: String
    public let secondName: String?
    public let themeID: String
    /// Hide names/event titles on the lock screen when the user asks for privacy.
    public let hideDetails: Bool
    public let upcomingEvents: [Event]

    public init(startDate: LocalDate, timeZoneIdentifier: String, firstName: String, secondName: String?,
                themeID: String, hideDetails: Bool, upcomingEvents: [Event]) {
        self.startDate = startDate
        self.timeZoneIdentifier = timeZoneIdentifier
        self.firstName = firstName
        self.secondName = secondName
        self.themeID = themeID
        self.hideDetails = hideDetails
        self.upcomingEvents = upcomingEvents
    }

    public var timeZone: TimeZone { TimeZone(identifier: timeZoneIdentifier) ?? .current }

    /// Same convention as Home (elapsed days, start = day 0) — never a separate formula.
    public func elapsedDays(at date: Date) -> Int? {
        try? LoveCounter(startDate: startDate, timeZone: timeZone).elapsedDays(at: date)
    }

    public func nextMilestone(at date: Date) -> UpcomingMilestone {
        MilestoneCalculator(startDate: startDate).nextDayMilestone(onOrAfter: LocalDate(date, in: timeZone))
    }

    /// Start of each of the next `days` days in the couple timezone: when the counter changes.
    public func dayBoundaries(after date: Date, days: Int = 7) -> [Date] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let startOfToday = calendar.startOfDay(for: date)
        return (1...days).compactMap { calendar.date(byAdding: .day, value: $0, to: startOfToday) }
    }
}

public enum WidgetSnapshotStore {
    public static let appGroup = "group.com.example.ourdays" // TODO(owner): match the real App Group id
    static let key = "widget.snapshot.v1"

    public static func load(defaults: UserDefaults? = UserDefaults(suiteName: appGroup)) -> WidgetSnapshot? {
        guard let data = defaults?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    public static func save(_ snapshot: WidgetSnapshot, defaults: UserDefaults? = UserDefaults(suiteName: appGroup)) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults?.set(data, forKey: key)
    }

    public static func clear(defaults: UserDefaults? = UserDefaults(suiteName: appGroup)) {
        defaults?.removeObject(forKey: key)
    }
}
