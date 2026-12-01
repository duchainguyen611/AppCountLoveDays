import SwiftUI

/// Theme and Light/Dark/System (spec §3.3, §5.9). Per-device only.
struct AppearanceSettingsView: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(\.palette) private var palette
    @AppStorage("special.enabled") private var specialModeEnabled = true

    var body: some View {
        @Bindable var store = themeStore
        Form {
            Section {
                ThemePicker(selection: $store.themeID)
                    .padding(.vertical, Spacing.xs)
            } header: {
                Text("settings.theme")
            }

            Section {
                Picker("settings.appearance", selection: $store.appearance) {
                    ForEach(AppearanceMode.allCases) { Text($0.titleKey).tag($0) }
                }
                .pickerStyle(.segmented)
                .disabled(themeStore.isAppearanceLockedByTheme)
            } header: {
                Text("settings.appearance")
            } footer: {
                if themeStore.isAppearanceLockedByTheme {
                    Text("settings.appearance.lockedByTheme")
                }
            }

            Section {
                Toggle("special.toggle", isOn: $specialModeEnabled)
            } footer: {
                Text("special.footer")
            }
        }
        .odScreenBackground()
        .navigationTitle("settings.personalization")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Accessibility-related app preferences.
struct AccessibilitySettingsView: View {
    @AppStorage(PreferenceKeys.hapticsEnabled) private var hapticsEnabled = true

    var body: some View {
        Form {
            Section {
                Toggle("settings.haptics", isOn: $hapticsEnabled)
            } footer: {
                Text("settings.accessibility.footer")
            }
        }
        .odScreenBackground()
        .navigationTitle("settings.accessibility")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack { AppearanceSettingsView() }
        .environment(ThemeStore())
}
