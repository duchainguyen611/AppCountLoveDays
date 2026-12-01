import SwiftUI

/// Empty state with optional CTA (spec §14).
struct EmptyStateView: View {
    @Environment(\.palette) private var palette
    let systemImage: String
    let title: LocalizedStringKey
    var message: LocalizedStringKey?
    var actionTitle: LocalizedStringKey?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: Spacing.md) {
            Image(systemName: systemImage)
                .font(.system(size: 44))
                .foregroundStyle(palette.accent)
                .accessibilityHidden(true)
            Text(title)
                .font(.odEmotionalTitle)
                .foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.center)
            if let message {
                Text(message)
                    .font(.odBody)
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
            }
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.odPrimary)
                    .padding(.top, Spacing.xs)
            }
        }
        .padding(Spacing.lg)
        .frame(maxWidth: .infinity)
    }
}

/// Error state with retry.
struct ErrorStateView: View {
    @Environment(\.palette) private var palette
    let message: LocalizedStringKey
    let retry: () -> Void

    var body: some View {
        VStack(spacing: Spacing.md) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 40))
                .foregroundStyle(palette.action)
                .accessibilityHidden(true)
            Text(message)
                .font(.odBody)
                .foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.center)
            Button("common.retry", action: retry)
                .buttonStyle(.odSecondary)
                .frame(maxWidth: 220)
        }
        .padding(Spacing.lg)
        .frame(maxWidth: .infinity)
    }
}

/// Shimmer-free skeleton block (respects Reduce Motion by not animating at all).
struct LoadingSkeleton: View {
    @Environment(\.palette) private var palette
    var height: CGFloat = 120

    var body: some View {
        RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
            .fill(palette.blush)
            .frame(height: height)
            .accessibilityLabel(Text("common.loading"))
    }
}

/// Transient message shown at the bottom of a screen.
struct ToastMessage: Equatable, Identifiable {
    let id = UUID()
    let text: LocalizedStringKey
    var isError = false

    static func == (lhs: ToastMessage, rhs: ToastMessage) -> Bool { lhs.id == rhs.id }
}

private struct ToastModifier: ViewModifier {
    @Environment(\.palette) private var palette
    @Binding var toast: ToastMessage?

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let toast {
                Label {
                    Text(toast.text)
                } icon: {
                    Image(systemName: toast.isError ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(palette.onAction)
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.sm)
                .background(palette.action, in: Capsule())
                .padding(.bottom, Spacing.md)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: toast.id) {
                    try? await Task.sleep(for: .seconds(2.5))
                    withAnimation { self.toast = nil }
                }
                .onAppear {
                    AccessibilityNotification.Announcement(Text(toast.text)).post()
                }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: toast)
    }
}

extension View {
    func toast(_ toast: Binding<ToastMessage?>) -> some View {
        modifier(ToastModifier(toast: toast))
    }
}

/// Labelled placeholder for screens delivered in a later phase (Debug builds only).
struct ComingSoonView: View {
    let title: LocalizedStringKey
    let phase: Int

    var body: some View {
        EmptyStateView(
            systemImage: "hammer",
            title: title,
            message: "common.comingSoon.phase \(phase)"
        )
        .frame(maxHeight: .infinity)
        .odScreenBackground()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
