import SwiftUI

/// Spacing scale 4/8/12/16/24/32 pt (spec §3.2).
enum Spacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
    /// Horizontal screen margin (16–20 pt).
    static let screen: CGFloat = 20
}

enum Radius {
    static let card: CGFloat = 22
    static let button: CGFloat = 16
    static let small: CGFloat = 12
}

enum Metrics {
    static let minTouch: CGFloat = 44
    static let primaryButtonHeight: CGFloat = 52
}

enum Motion {
    static let tabChange = Animation.easeInOut(duration: 0.2)
    static let counterTap = Animation.spring(response: 0.3, dampingFraction: 0.6)
    static let themeChange = Animation.easeInOut(duration: 0.35)
}

/// Typography (spec §3.2). Text styles keep Dynamic Type; counter uses `@ScaledMetric` in the component.
extension Font {
    /// Emotional titles — New York / system serif.
    static let odEmotionalTitle = Font.system(.title, design: .serif).weight(.semibold)
    static let odLargeTitle = Font.system(.largeTitle, design: .default).weight(.bold)
    static let odCardTitle = Font.system(.headline, design: .default)
    static let odBody = Font.system(.body)
    static let odCaption = Font.system(.footnote)

    /// SF Rounded, monospaced digits for counters.
    static func odCounter(size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .rounded).monospacedDigit()
    }
}

/// Settings key for the optional haptics toggle (spec §3.2 "Haptic nhẹ, tùy chọn tắt").
enum PreferenceKeys {
    static let hapticsEnabled = "accessibility.hapticsEnabled"
}
