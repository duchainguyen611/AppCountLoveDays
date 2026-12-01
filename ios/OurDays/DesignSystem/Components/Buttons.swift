import SwiftUI

/// Main call-to-action: ~52 pt tall, 16 pt radius, AA-contrast `action`/`onAction` colors.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(palette.onAction)
            .frame(maxWidth: .infinity, minHeight: Metrics.primaryButtonHeight)
            .padding(.horizontal, Spacing.md)
            .background(palette.action, in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
            .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.45)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Secondary action: outlined, uses the action color for text.
struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(palette.textPrimary)
            .frame(maxWidth: .infinity, minHeight: Metrics.primaryButtonHeight)
            .padding(.horizontal, Spacing.md)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.button, style: .continuous).strokeBorder(palette.action, lineWidth: 1.5))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.45)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var odPrimary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    static var odSecondary: SecondaryButtonStyle { SecondaryButtonStyle() }
}

/// Card container: surface color, 22 pt continuous radius, soft shadow.
struct CardModifier: ViewModifier {
    @Environment(\.palette) private var palette
    var padding: CGFloat = Spacing.md

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .shadow(color: .black.opacity(0.05), radius: 12, y: 4)
    }
}

extension View {
    func odCard(padding: CGFloat = Spacing.md) -> some View {
        modifier(CardModifier(padding: padding))
    }

    /// Screen background that follows the active theme.
    func odScreenBackground() -> some View {
        modifier(ScreenBackgroundModifier())
    }
}

private struct ScreenBackgroundModifier: ViewModifier {
    @Environment(\.palette) private var palette
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(palette.background.ignoresSafeArea())
    }
}

#Preview {
    VStack(spacing: Spacing.md) {
        Button("common.continue") {}.buttonStyle(.odPrimary)
        Button("common.cancel") {}.buttonStyle(.odSecondary)
        Button("common.continue") {}.buttonStyle(.odPrimary).disabled(true)
    }
    .padding()
    .odScreenBackground()
}
