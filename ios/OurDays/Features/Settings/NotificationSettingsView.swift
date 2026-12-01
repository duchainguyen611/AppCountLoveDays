import SwiftUI
import UserNotifications

/// Per-device notification preferences (spec §6). Stored in this iPhone's UserDefaults only —
/// never synced, so each partner keeps their own morning/night times.
/// Phase 1 persists the choices; Phase 4 schedules them with UNCalendarNotificationTrigger.
enum NotificationPreferenceKeys {
    static let morningEnabled = "notifications.morning.enabled"
    static let morningMinutes = "notifications.morning.minutes"
    static let nightEnabled = "notifications.night.enabled"
    static let nightMinutes = "notifications.night.minutes"
    static let events = "notifications.events.enabled"
    static let milestones = "notifications.milestones.enabled"
    static let interactions = "notifications.interactions.enabled"
    static let sound = "notifications.sound.enabled"

    /// Defaults proposed by the spec: 07:00 and 22:30.
    static let defaultMorningMinutes = 7 * 60
    static let defaultNightMinutes = 22 * 60 + 30
}

struct NotificationSettingsView: View {
    @Environment(\.palette) private var palette

    @AppStorage(NotificationPreferenceKeys.morningEnabled) private var morningEnabled = true
    @AppStorage(NotificationPreferenceKeys.morningMinutes) private var morningMinutes = NotificationPreferenceKeys.defaultMorningMinutes
    @AppStorage(NotificationPreferenceKeys.nightEnabled) private var nightEnabled = true
    @AppStorage(NotificationPreferenceKeys.nightMinutes) private var nightMinutes = NotificationPreferenceKeys.defaultNightMinutes
    @AppStorage(NotificationPreferenceKeys.events) private var eventsEnabled = true
    @AppStorage(NotificationPreferenceKeys.milestones) private var milestonesEnabled = true
    @AppStorage(NotificationPreferenceKeys.interactions) private var interactionsEnabled = true
    @AppStorage(NotificationPreferenceKeys.sound) private var soundEnabled = true

    let container: AppContainer
    @State private var status: UNAuthorizationStatus = .notDetermined
    @State private var scheduler = LocalNotificationScheduler()

    /// Any change re-plans the schedule on this device only.
    private var signature: String {
        "\(morningEnabled)\(morningMinutes)\(nightEnabled)\(nightMinutes)\(eventsEnabled)\(milestonesEnabled)\(soundEnabled)\(interactionsEnabled)\(status.rawValue)"
    }

    var body: some View {
        Form {
            permissionSection
            Section {
                Toggle(isOn: $morningEnabled) {
                    Label("notif.morning", systemImage: "sun.max.fill")
                }
                if morningEnabled {
                    DatePicker("notif.time", selection: timeBinding($morningMinutes), displayedComponents: .hourAndMinute)
                    LabeledContent("notif.content", value: String(localized: "notif.content.auto"))
                }
                Toggle(isOn: $nightEnabled) {
                    Label("notif.night", systemImage: "moon.stars.fill")
                }
                if nightEnabled {
                    DatePicker("notif.time", selection: timeBinding($nightMinutes), displayedComponents: .hourAndMinute)
                    LabeledContent("notif.content", value: String(localized: "notif.content.auto"))
                }
            } header: {
                Text("notif.section.daily")
            } footer: {
                Text("notif.footer.perDevice")
            }

            Section("notif.section.other") {
                Toggle("notif.events", isOn: $eventsEnabled)
                Toggle("notif.milestones", isOn: $milestonesEnabled)
                Toggle("notif.interactions", isOn: $interactionsEnabled)
                Toggle("notif.sound", isOn: $soundEnabled)
            }

            Section {
                Text("notif.preview.morning")
                Text("notif.preview.night")
            } header: {
                Text("notif.section.preview")
            } footer: {
                Text("notif.footer.phase")
            }
            .foregroundStyle(palette.textSecondary)
        }
        .odScreenBackground()
        .navigationTitle("settings.notifications")
        .navigationBarTitleDisplayMode(.inline)
        .task { status = await scheduler.authorizationStatus() }
        .task(id: signature) {
            await NotificationCoordinator(container: container, scheduler: scheduler).refresh()
            if container.isLive { await PushRegistrar.refresh() }
        }
    }

    @ViewBuilder
    private var permissionSection: some View {
        switch status {
        case .notDetermined:
            Section {
                Button("notif.permission.enable") {
                    Task {
                        _ = await scheduler.requestAuthorization()
                        status = await scheduler.authorizationStatus()
                    }
                }
            } footer: {
                Text("notif.permission.why")
            }
        case .denied:
            Section {
                Button("notif.permission.openSettings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
            } footer: {
                Text("notif.permission.denied")
            }
        default:
            EmptyView()
        }
    }

    /// Bridges "minutes since midnight" storage to a DatePicker `Date` in the device timezone.
    private func timeBinding(_ minutes: Binding<Int>) -> Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(bySettingHour: minutes.wrappedValue / 60, minute: minutes.wrappedValue % 60, second: 0, of: Date()) ?? Date()
            },
            set: { date in
                let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                minutes.wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            }
        )
    }
}

#Preview {
    NavigationStack { NotificationSettingsView(container: .preview) }
}
