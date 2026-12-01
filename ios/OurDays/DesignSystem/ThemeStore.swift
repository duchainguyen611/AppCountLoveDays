import SwiftUI
import Observation

enum AppearanceMode: String, CaseIterable, Identifiable, Sendable {
    case system, light, dark
    var id: String { rawValue }
    var titleKey: LocalizedStringKey {
        switch self {
        case .system: "settings.appearance.system"
        case .light: "settings.appearance.light"
        case .dark: "settings.appearance.dark"
        }
    }
}

/// Per-device personalization (spec §11.2: theme is private to each iPhone, never synced).
@MainActor
@Observable
final class ThemeStore {
    private enum Keys {
        static let theme = "personalization.themeID"
        static let appearance = "personalization.appearance"
    }

    private let defaults: UserDefaults

    var themeID: ThemeID {
        didSet { defaults.set(themeID.rawValue, forKey: Keys.theme) }
    }

    var appearance: AppearanceMode {
        didSet { defaults.set(appearance.rawValue, forKey: Keys.appearance) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        themeID = ThemeID(rawValue: defaults.string(forKey: Keys.theme) ?? "") ?? .ourDays
        appearance = AppearanceMode(rawValue: defaults.string(forKey: Keys.appearance) ?? "") ?? .system
    }

    var theme: AppTheme { AppTheme.theme(for: themeID) }
    var palette: ThemePalette { ThemePalette(theme: theme) }

    /// Fixed-appearance themes override the Light/Dark/System choice.
    var colorScheme: ColorScheme? {
        if let fixed = theme.fixedScheme { return fixed }
        switch appearance {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var isAppearanceLockedByTheme: Bool { theme.fixedScheme != nil }
}
