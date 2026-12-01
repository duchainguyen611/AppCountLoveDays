import SwiftUI

/// Full-screen effect when opening a partner interaction (spec §5.8, §9: heart particles ~1.5 s).
/// Has close and "send back" buttons; particles are static with Reduce Motion and stop when closed.
struct InteractionReceivedView: View {
    let type: InteractionType
    let container: AppContainer
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sender: InteractionSender
    @State private var start = Date()

    init(type: InteractionType, container: AppContainer) {
        self.type = type
        self.container = container
        _sender = State(initialValue: InteractionSender(repository: container.interactionRepository))
    }

    var body: some View {
        ZStack {
            palette.blush.ignoresSafeArea()
            if !reduceMotion {
                TimelineView(.animation(minimumInterval: 1 / 60, paused: false)) { context in
                    Canvas { ctx, size in
                        let t = context.date.timeIntervalSince(start)
                        guard t < 1.6 else { return } // finite: no particles running in the background
                        for i in 0..<28 {
                            let seed = Double(i) * 12.9898
                            let x = (sin(seed) * 0.5 + 0.5) * size.width
                            let rise = t * (220 + 80 * cos(seed))
                            let y = size.height * 0.75 - rise
                            let opacity = max(0, 1 - t / 1.6)
                            var heart = ctx.resolve(Image(systemName: "heart.fill"))
                            heart.shading = .color(palette.accent.opacity(opacity))
                            ctx.draw(heart, at: CGPoint(x: x, y: y))
                        }
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            VStack(spacing: Spacing.lg) {
                Image(systemName: type.systemImage)
                    .font(.system(size: 88))
                    .foregroundStyle(palette.action)
                    .symbolEffect(.bounce, options: .nonRepeating, value: start)
                    .accessibilityHidden(true)
                Text(type.titleKey)
                    .font(.odEmotionalTitle)
                    .foregroundStyle(palette.textPrimary)
                Text("interaction.received.fromPartner")
                    .font(.odBody)
                    .foregroundStyle(palette.textSecondary)
                Button {
                    Task { await sender.send(type, isPaired: true) }
                } label: {
                    Text(sender.state(for: type) == .sent ? LocalizedStringKey("interaction.state.sent") : LocalizedStringKey("interaction.received.sendBack"))
                }
                .buttonStyle(.odPrimary)
                .disabled(sender.state(for: type) == .sending)
                Button("common.close") { dismiss() }
                    .buttonStyle(.odSecondary)
            }
            .padding(Spacing.xl)
        }
        .toast($sender.toast)
        .onAppear { start = Date() }
    }
}

/// Wraps an interaction type for `.fullScreenCover(item:)`.
struct ReceivedInteraction: Identifiable {
    let type: InteractionType
    var id: String { type.rawValue }
}
