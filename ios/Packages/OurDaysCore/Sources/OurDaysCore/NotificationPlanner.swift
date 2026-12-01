import Foundation

/// Time of day in the device's local timezone (spec §6: morning/night follow the local device time).
public struct DailyTime: Hashable, Codable, Sendable {
    public let hour: Int
    public let minute: Int

    public init(hour: Int, minute: Int) {
        self.hour = min(max(hour, 0), 23)
        self.minute = min(max(minute, 0), 59)
    }

    public init(minutesSinceMidnight: Int) {
        let m = ((minutesSinceMidnight % 1440) + 1440) % 1440
        self.init(hour: m / 60, minute: m % 60)
    }

    public var minutesSinceMidnight: Int { hour * 60 + minute }

    public static let defaultMorning = DailyTime(hour: 7, minute: 0)
    public static let defaultNight = DailyTime(hour: 22, minute: 30)
    public static let defaultEvent = DailyTime(hour: 8, minute: 0)
    public static let defaultMilestone = DailyTime(hour: 9, minute: 0)
}

/// What a notification is about. The app maps these to localized text, so Core stays string-free.
public enum PlannedContent: Hashable, Sendable {
    case goodMorning
    case goodNight
    /// `daysBefore` 0 = the day itself.
    case event(eventID: String, title: String, occurrence: LocalDate, daysBefore: Int)
    case dayMilestone(days: Int)
    case anniversary(years: Int)
}

public struct PlannedNotification: Hashable, Sendable {
    /// Stable identifier: re-planning replaces instead of duplicating (spec §6).
    public let id: String
    public let content: PlannedContent
    /// Calendar date the notification fires on (`nil` for repeating daily ones).
    public let date: LocalDate?
    public let time: DailyTime
    public let repeatsDaily: Bool
}

public struct PlannableEvent: Hashable, Sendable {
    public let id: String
    public let title: String
    public let date: LocalDate
    public let recurrence: Recurrence
    public let reminder: ReminderOffset?

    public init(id: String, title: String, date: LocalDate, recurrence: Recurrence, reminder: ReminderOffset?) {
        self.id = id
        self.title = title
        self.date = date
        self.recurrence = recurrence
        self.reminder = reminder
    }
}

/// Per-device preferences (never synced to the partner, spec §6).
public struct NotificationPreferences: Hashable, Codable, Sendable {
    public var morningEnabled = true
    public var morning = DailyTime.defaultMorning
    public var nightEnabled = true
    public var night = DailyTime.defaultNight
    public var eventsEnabled = true
    public var eventTime = DailyTime.defaultEvent
    public var milestonesEnabled = true
    public var milestoneTime = DailyTime.defaultMilestone

    public init() {}
}

/// Builds the full set of local notifications to schedule.
///
/// - Daily morning/night use one repeating request each with fixed content (works offline, no
///   background refresh needed).
/// - Events and milestones are one-off requests within a finite `horizonDays` window and are
///   re-planned whenever the app runs or data changes.
/// - The total stays under iOS's 64 pending-request limit, keeping the daily ones first.
public struct NotificationPlanner: Sendable {
    public static let iosPendingLimit = 64

    public var horizonDays: Int
    public var limit: Int

    public init(horizonDays: Int = 60, limit: Int = NotificationPlanner.iosPendingLimit) {
        self.horizonDays = horizonDays
        self.limit = limit
    }

    /// - Parameters:
    ///   - today: device-local calendar date now
    ///   - nowTime: device-local time now (items earlier today are skipped)
    ///   - relationshipStart: shared start date, `nil` if no couple space yet
    public func plan(
        preferences p: NotificationPreferences,
        today: LocalDate,
        nowTime: DailyTime,
        relationshipStart: LocalDate?,
        events: [PlannableEvent]
    ) -> [PlannedNotification] {
        var daily: [PlannedNotification] = []
        if p.morningEnabled {
            daily.append(PlannedNotification(id: "daily.morning", content: .goodMorning, date: nil, time: p.morning, repeatsDaily: true))
        }
        if p.nightEnabled {
            daily.append(PlannedNotification(id: "daily.night", content: .goodNight, date: nil, time: p.night, repeatsDaily: true))
        }

        let end = today.adding(days: horizonDays)
        func isUpcoming(_ date: LocalDate, _ time: DailyTime) -> Bool {
            date <= end && (date > today || (date == today && time.minutesSinceMidnight > nowTime.minutesSinceMidnight))
        }

        var oneOff: [PlannedNotification] = []

        if p.eventsEnabled {
            for event in events {
                guard let reminder = event.reminder else { continue }
                // Look at enough occurrences to cover the window (monthly events recur).
                var from = today
                for _ in 0..<4 {
                    guard let occurrence = event.recurrence.nextOccurrence(of: event.date, onOrAfter: from) else { break }
                    let fire = reminder.reminderDate(for: occurrence)
                    if fire > end { break }
                    if isUpcoming(fire, p.eventTime) {
                        oneOff.append(PlannedNotification(
                            id: "event.\(event.id).\(occurrence.isoString)",
                            content: .event(eventID: event.id, title: event.title, occurrence: occurrence, daysBefore: reminder.rawValue),
                            date: fire, time: p.eventTime, repeatsDaily: false
                        ))
                    }
                    if event.recurrence == .none { break }
                    from = occurrence.adding(days: 1)
                }
            }
        }

        if p.milestonesEnabled, let start = relationshipStart, start <= today {
            let calc = MilestoneCalculator(startDate: start)
            let day = calc.nextDayMilestone(onOrAfter: today)
            if case .days(let n) = day.milestone.kind, isUpcoming(day.milestone.date, p.milestoneTime) {
                oneOff.append(PlannedNotification(id: "milestone.days.\(n)", content: .dayMilestone(days: n), date: day.milestone.date, time: p.milestoneTime, repeatsDaily: false))
            }
            let anniversary = calc.nextAnniversary(onOrAfter: today)
            if case .anniversary(let years) = anniversary.milestone.kind, isUpcoming(anniversary.milestone.date, p.milestoneTime) {
                oneOff.append(PlannedNotification(id: "milestone.anniversary.\(years)", content: .anniversary(years: years), date: anniversary.milestone.date, time: p.milestoneTime, repeatsDaily: false))
            }
        }

        oneOff.sort { ($0.date!, $0.time.minutesSinceMidnight, $0.id) < ($1.date!, $1.time.minutesSinceMidnight, $1.id) }
        var seen = Set<String>()
        let unique = oneOff.filter { seen.insert($0.id).inserted }
        return daily + unique.prefix(max(0, limit - daily.count))
    }
}

private func < (lhs: (LocalDate, Int, String), rhs: (LocalDate, Int, String)) -> Bool {
    if lhs.0 != rhs.0 { return lhs.0 < rhs.0 }
    if lhs.1 != rhs.1 { return lhs.1 < rhs.1 }
    return lhs.2 < rhs.2
}
