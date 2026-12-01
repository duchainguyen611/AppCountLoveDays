import Foundation
import OurDaysCore
import WidgetKit

/// Writes the minimal widget snapshot to the App Group and asks WidgetKit to reload (spec §8).
enum WidgetSync {
    /// Per-device privacy choice: hide names and event titles in widgets.
    static let hideDetailsKey = "widget.hideDetails"

    static var hidesDetails: Bool {
        get { UserDefaults(suiteName: WidgetSnapshotStore.appGroup)?.bool(forKey: hideDetailsKey) ?? false }
        set {
            UserDefaults(suiteName: WidgetSnapshotStore.appGroup)?.set(newValue, forKey: hideDetailsKey)
        }
    }

    static func update(couple: Couple, me: UserProfile, partner: UserProfile?, events: [CoupleEvent], today: LocalDate) {
        let upcoming = events
            .compactMap { event -> WidgetSnapshot.Event? in
                guard let date = event.recurrence.nextOccurrence(of: event.date, onOrAfter: today) else { return nil }
                return WidgetSnapshot.Event(title: event.title, date: date)
            }
            .sorted { $0.date < $1.date }
        let snapshot = WidgetSnapshot(
            startDate: couple.relationshipStartDate,
            timeZoneIdentifier: couple.timeZoneIdentifier,
            firstName: me.displayName,
            secondName: partner?.displayName,
            themeID: UserDefaults.standard.string(forKey: "personalization.themeID") ?? ThemeID.ourDays.rawValue,
            hideDetails: hidesDetails,
            upcomingEvents: Array(upcoming.prefix(5))
        )
        guard snapshot != WidgetSnapshotStore.load() else { return }
        WidgetSnapshotStore.save(snapshot)
        WatchSync.shared.push(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// On sign-out / unlink: widgets must stop showing the couple's data (spec §8).
    static func clear() {
        WidgetSnapshotStore.clear()
        WatchSync.shared.push(nil)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
