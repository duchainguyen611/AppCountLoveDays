import SwiftUI

/// Profile / Settings hub (spec §5.9). Sections not built yet appear as "coming soon" in Debug only.
struct ProfileView: View {
    @Environment(\.palette) private var palette

    private struct Row: Identifiable {
        let id: String
        let systemImage: String
        let titleKey: LocalizedStringKey
        let phase: Int
    }

    private let pendingRows: [(header: LocalizedStringKey, rows: [Row])] = [
        ("settings.section.account", [
            Row(id: "account", systemImage: "person.fill", titleKey: "settings.account", phase: 2),
        ]),
        ("settings.section.couple", [
            Row(id: "couple", systemImage: "heart.fill", titleKey: "settings.couple", phase: 2),
        ]),
        ("settings.section.more", [
            Row(id: "widget", systemImage: "square.grid.2x2.fill", titleKey: "settings.widget", phase: 5),
            Row(id: "security", systemImage: "faceid", titleKey: "settings.security", phase: 5),
            Row(id: "data", systemImage: "externaldrive.fill", titleKey: "settings.data", phase: 5),
        ]),
    ]

    var body: some View {
        NavigationStack {
            List {
                if FeatureFlags.showsUnfinishedFeatures {
                    ForEach(pendingRows.indices, id: \.self) { index in
                        let group = pendingRows[index]
                        Section(group.header) {
                            ForEach(group.rows) { row in
                                NavigationLink {
                                    ComingSoonView(title: row.titleKey, phase: row.phase)
                                } label: {
                                    SettingsRow(systemImage: row.systemImage, title: row.titleKey, value: "common.comingSoon")
                                }
                            }
                        }
                    }
                }

                Section("settings.section.app") {
                    NavigationLink {
                        AppearanceSettingsView()
                    } label: {
                        SettingsRow(systemImage: "paintpalette.fill", title: "settings.personalization")
                    }
                    if FeatureFlags.isVisible(.localNotifications) {
                        NavigationLink {
                            NotificationSettingsView()
                        } label: {
                            SettingsRow(systemImage: "bell.badge.fill", title: "settings.notifications")
                        }
                    }
                    NavigationLink {
                        AccessibilitySettingsView()
                    } label: {
                        SettingsRow(systemImage: "accessibility", title: "settings.accessibility")
                    }
                }

                Section {
                    LabeledContent("settings.version", value: Bundle.main.appVersion)
                } footer: {
                    Text("settings.privacyPromise")
                }
            }
            .odScreenBackground()
            .navigationTitle("tab.profile")
        }
    }
}

private extension Bundle {
    var appVersion: String {
        let version = infoDictionary?["CFBundleShortVersionString"] as? String ?? "–"
        let build = infoDictionary?["CFBundleVersion"] as? String ?? "–"
        return "\(version) (\(build))"
    }
}

#Preview {
    ProfileView().environment(ThemeStore())
}
