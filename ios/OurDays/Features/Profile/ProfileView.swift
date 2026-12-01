import SwiftUI

/// Profile / Settings hub (spec §5.9).
struct ProfileView: View {
    let container: AppContainer
    @Environment(\.palette) private var palette

    var body: some View {
        NavigationStack {
            List {
                Section("settings.section.couple") {
                    NavigationLink {
                        CoupleSettingsView(container: container)
                    } label: {
                        SettingsRow(systemImage: "heart.fill", title: "settings.couple")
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
                            NotificationSettingsView(container: container)
                        } label: {
                            SettingsRow(systemImage: "bell.badge.fill", title: "settings.notifications")
                        }
                    }
                    NavigationLink {
                        WidgetSettingsView()
                    } label: {
                        SettingsRow(systemImage: "square.grid.2x2.fill", title: "settings.widget")
                    }
                    NavigationLink {
                        AccessibilitySettingsView()
                    } label: {
                        SettingsRow(systemImage: "accessibility", title: "settings.accessibility")
                    }
                }

                Section("settings.section.privacy") {
                    NavigationLink {
                        SecuritySettingsView()
                    } label: {
                        SettingsRow(systemImage: "faceid", title: "settings.security")
                    }
                    NavigationLink {
                        DataSettingsView(container: container)
                    } label: {
                        SettingsRow(systemImage: "externaldrive.fill", title: "settings.data")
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

#if DEBUG
#Preview {
    ProfileView(container: .preview)
        .environment(ThemeStore())
        .environment(AppLock())
        .environment(SessionStore(auth: InMemoryAuthService(), coupleRepository: AppContainer.preview.coupleRepository))
}
#endif
