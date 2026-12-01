import Foundation
import OurDaysCore
import UserNotifications

/// Reads the per-device preferences written by NotificationSettingsView (spec §6).
enum NotificationPreferenceStore {
    static func load(_ defaults: UserDefaults = .standard) -> NotificationPreferences {
        func bool(_ key: String) -> Bool { defaults.object(forKey: key) as? Bool ?? true }
        func time(_ key: String, _ fallback: Int) -> DailyTime {
            DailyTime(minutesSinceMidnight: defaults.object(forKey: key) as? Int ?? fallback)
        }
        var p = NotificationPreferences()
        p.morningEnabled = bool(NotificationPreferenceKeys.morningEnabled)
        p.morning = time(NotificationPreferenceKeys.morningMinutes, NotificationPreferenceKeys.defaultMorningMinutes)
        p.nightEnabled = bool(NotificationPreferenceKeys.nightEnabled)
        p.night = time(NotificationPreferenceKeys.nightMinutes, NotificationPreferenceKeys.defaultNightMinutes)
        p.eventsEnabled = bool(NotificationPreferenceKeys.events)
        p.milestonesEnabled = bool(NotificationPreferenceKeys.milestones)
        return p
    }

    static func soundEnabled(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: NotificationPreferenceKeys.sound) as? Bool ?? true
    }
}

/// Applies a `NotificationPlanner` plan to UNUserNotificationCenter.
/// Stable identifiers mean re-applying replaces requests instead of duplicating them; requests we
/// own that are no longer planned (time changed, toggled off, event deleted) are removed.
@MainActor
final class LocalNotificationScheduler {
    static let ownedPrefixes = ["daily.", "event.", "milestone."]

    private let center: UNUserNotificationCenter

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    /// Asked only from a user action in Settings (contextual permission, spec §6).
    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    func apply(_ plan: [PlannedNotification], soundEnabled: Bool) async {
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        let planned = Set(plan.map(\.id))
        let stale = pending.filter { id in Self.ownedPrefixes.contains { id.hasPrefix($0) } && !planned.contains(id) }
        center.removePendingNotificationRequests(withIdentifiers: stale)

        for item in plan {
            let content = UNMutableNotificationContent()
            let text = Self.text(for: item.content)
            content.title = text.title
            content.body = text.body
            content.threadIdentifier = item.repeatsDaily ? "daily" : "reminders"
            if soundEnabled { content.sound = .default }
            content.userInfo = ["kind": item.id.components(separatedBy: ".").first ?? ""]

            var components = DateComponents(hour: item.time.hour, minute: item.time.minute)
            if let date = item.date {
                components.year = date.year
                components.month = date.month
                components.day = date.day
            }
            // Device-local calendar/timezone: 07:00 means 07:00 wherever the phone is.
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: item.repeatsDaily)
            try? await center.add(UNNotificationRequest(identifier: item.id, content: content, trigger: trigger))
        }
    }

    func removeAll() {
        Task {
            let ids = await center.pendingNotificationRequests().map(\.identifier)
                .filter { id in Self.ownedPrefixes.contains { id.hasPrefix($0) } }
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }

    /// App-generated greetings are clearly the app's, never presented as sent by the partner (spec §6).
    static func text(for content: PlannedContent) -> (title: String, body: String) {
        switch content {
        case .goodMorning:
            (String(localized: "notif.morning.title"), String(localized: "notif.morning.body"))
        case .goodNight:
            (String(localized: "notif.night.title"), String(localized: "notif.night.body"))
        case .event(_, let title, _, let daysBefore):
            (title, daysBefore == 0 ? String(localized: "notif.event.today") : String(localized: "notif.event.daysLeft \(daysBefore)"))
        case .dayMilestone(let days):
            (String(localized: "notif.milestone.title \(days)"), String(localized: "notif.milestone.body \(days)"))
        case .anniversary(let years):
            (String(localized: "notif.anniversary.title \(years)"), String(localized: "notif.anniversary.body"))
        }
    }
}

/// Re-plans local notifications from current data + preferences. Called on launch, when the app
/// becomes active, and when settings or events change (iOS gives no guaranteed daily background run).
@MainActor
final class NotificationCoordinator {
    private let container: AppContainer
    private let scheduler: LocalNotificationScheduler
    private let planner = NotificationPlanner()

    /// `scheduler` is optional so the default is created inside this main-actor initializer.
    init(container: AppContainer, scheduler: LocalNotificationScheduler? = nil) {
        self.container = container
        self.scheduler = scheduler ?? LocalNotificationScheduler()
    }

    func refresh() async {
        let status = await scheduler.authorizationStatus()
        guard status == .authorized || status == .provisional || status == .ephemeral else { return }
        let couple = try? await container.coupleRepository.activeCouple()
        let events = (try? await container.eventRepository.events()) ?? []
        let now = container.clock.now
        let today = LocalDate(now, in: .current)
        let parts = Calendar.current.dateComponents([.hour, .minute], from: now)
        let plan = planner.plan(
            preferences: NotificationPreferenceStore.load(),
            today: today,
            nowTime: DailyTime(hour: parts.hour ?? 0, minute: parts.minute ?? 0),
            relationshipStart: couple?.relationshipStartDate,
            events: events.map { PlannableEvent(id: $0.id, title: $0.title, date: $0.date, recurrence: $0.recurrence, reminder: $0.reminder) }
        )
        await scheduler.apply(plan, soundEnabled: NotificationPreferenceStore.soundEnabled())
    }
}
