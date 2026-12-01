import SwiftUI
import UIKit

/// Raw hex values for one appearance of a theme.
///
/// `accent` / `accentSecondary` are decorative only. Text and buttons must use
/// `textPrimary`, `textSecondary`, `action` + `onAction`, which are checked for
/// WCAG AA (≥ 4.5:1) by `scripts/check-contrast.mjs`. Keep the `name: 0xRRGGBB` format —
/// the script parses this file.
struct PaletteSpec: Sendable {
    let background: UInt32
    let surface: UInt32
    let blush: UInt32
    let accent: UInt32
    let accentSecondary: UInt32
    let action: UInt32
    let onAction: UInt32
    let textPrimary: UInt32
    let textSecondary: UInt32
}

enum ThemeID: String, CaseIterable, Identifiable, Codable, Sendable {
    case ourDays, sweetLove, lavenderDream, warmBeige, midnightLove, oceanTogether, matchaCouple, cherryBlossom, pureMinimal
    var id: String { rawValue }
}

struct AppTheme: Identifiable, Sendable {
    let id: ThemeID
    let light: PaletteSpec
    /// `nil` for single-appearance themes.
    let dark: PaletteSpec?
    /// Single-appearance themes force their scheme so text tokens stay readable.
    /// Assumption (docs/DECISIONS.md D-07): the spec gives one palette per named theme.
    let fixedScheme: ColorScheme?

    var nameKey: LocalizedStringKey {
        switch id {
        case .ourDays: "theme.ourDays"
        case .sweetLove: "theme.sweetLove"
        case .lavenderDream: "theme.lavenderDream"
        case .warmBeige: "theme.warmBeige"
        case .midnightLove: "theme.midnightLove"
        case .oceanTogether: "theme.oceanTogether"
        case .matchaCouple: "theme.matchaCouple"
        case .cherryBlossom: "theme.cherryBlossom"
        case .pureMinimal: "theme.pureMinimal"
        }
    }
}

extension AppTheme {
    static func theme(for id: ThemeID) -> AppTheme {
        all.first { $0.id == id } ?? ourDays
    }

    static let all: [AppTheme] = [ourDays, sweetLove, lavenderDream, warmBeige, midnightLove, oceanTogether, matchaCouple, cherryBlossom, pureMinimal]

    /// Default theme — spec §3.1 tokens, adaptive Light/Dark.
    static let ourDays = AppTheme(
        id: .ourDays,
        light: PaletteSpec(
            background: 0xFFF9F5, surface: 0xFFFFFF, blush: 0xF8DFE8,
            accent: 0xE88BAA, accentSecondary: 0xC5B5ED,
            action: 0xB4456E, onAction: 0xFFFFFF,
            textPrimary: 0x45323F, textSecondary: 0x6F5A66
        ),
        dark: PaletteSpec(
            background: 0x18151F, surface: 0x282333, blush: 0x362B43,
            accent: 0xEDA4C4, accentSecondary: 0xB9A1EA,
            action: 0xEDA4C4, onAction: 0x18151F,
            textPrimary: 0xF8EFF6, textSecondary: 0xB5A5BC
        ),
        fixedScheme: nil
    )

    static let sweetLove = light(.sweetLove, background: 0xF8DEE7, surface: 0xFFF7F9, blush: 0xFBEAF0, accent: 0xD78DAA, action: 0x9A4A6D)
    static let lavenderDream = light(.lavenderDream, background: 0xE7DFF5, surface: 0xF7F3FF, blush: 0xF0EAFA, accent: 0x9D85CA, action: 0x7055A1)
    static let warmBeige = light(.warmBeige, background: 0xEBDCCA, surface: 0xFFF7EA, blush: 0xF4E9DC, accent: 0xB08E71, action: 0x795B42)
    static let oceanTogether = light(.oceanTogether, background: 0xD8EAF2, surface: 0xF0F9FC, blush: 0xE6F2F7, accent: 0x77A3BE, action: 0x3C6B86)
    static let matchaCouple = light(.matchaCouple, background: 0xE0ECD9, surface: 0xF4F8EF, blush: 0xEAF2E4, accent: 0x86A27B, action: 0x536E49)
    static let cherryBlossom = light(.cherryBlossom, background: 0xF7E3E7, surface: 0xFFF4F7, blush: 0xFBEDF0, accent: 0xC87789, action: 0xA04B5F)
    static let pureMinimal = light(.pureMinimal, background: 0xEEEEEE, surface: 0xFFFFFF, blush: 0xF5F5F5, accent: 0x6E6E6E, action: 0x595959)

    static let midnightLove = AppTheme(
        id: .midnightLove,
        light: PaletteSpec(
            background: 0x282138, surface: 0x3B304D, blush: 0x4A3D60,
            accent: 0xB598E0, accentSecondary: 0xEDA4C4,
            action: 0xB598E0, onAction: 0x282138,
            textPrimary: 0xF8EFF6, textSecondary: 0xD4C8E6
        ),
        dark: nil,
        fixedScheme: .dark
    )

    private static func light(_ id: ThemeID, background: UInt32, surface: UInt32, blush: UInt32, accent: UInt32, action: UInt32) -> AppTheme {
        AppTheme(
            id: id,
            light: PaletteSpec(
                background: background, surface: surface, blush: blush,
                accent: accent, accentSecondary: accent,
                action: action, onAction: 0xFFFFFF,
                textPrimary: 0x45323F, textSecondary: 0x6A5560
            ),
            dark: nil,
            fixedScheme: .light
        )
    }
}

/// Resolved SwiftUI colors for the active theme, injected through `\.palette`.
struct ThemePalette {
    let background: Color
    let surface: Color
    let blush: Color
    let accent: Color
    let accentSecondary: Color
    let action: Color
    let onAction: Color
    let textPrimary: Color
    let textSecondary: Color

    init(theme: AppTheme) {
        let l = theme.light
        let d = theme.dark ?? theme.light
        func c(_ kp: KeyPath<PaletteSpec, UInt32>) -> Color {
            let lightHex = l[keyPath: kp]
            let darkHex = d[keyPath: kp]
            return Color(uiColor: UIColor { traits in
                UIColor(hex: traits.userInterfaceStyle == .dark ? darkHex : lightHex)
            })
        }
        background = c(\.background)
        surface = c(\.surface)
        blush = c(\.blush)
        accent = c(\.accent)
        accentSecondary = c(\.accentSecondary)
        action = c(\.action)
        onAction = c(\.onAction)
        textPrimary = c(\.textPrimary)
        textSecondary = c(\.textSecondary)
    }

    static let `default` = ThemePalette(theme: .ourDays)

    var heroGradient: LinearGradient {
        LinearGradient(colors: [accent.opacity(0.35), accentSecondary.opacity(0.35)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = ThemePalette.default
}

extension EnvironmentValues {
    var palette: ThemePalette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
