import SwiftUI
import OurDaysCore

/// Countdown to a milestone or event (spec F02).
struct CountdownCard: View {
    @Environment(\.palette) private var palette
    let systemImage: String
    /// Pass `Text(key)` for app strings or `Text(verbatim:)` for user content.
    let title: Text
    let date: LocalDate
    let daysRemaining: Int

    var body: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(palette.action)
                .frame(width: Metrics.minTouch, height: Metrics.minTouch)
                .background(palette.blush, in: RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(title)
                    .font(.odCardTitle)
                    .foregroundStyle(palette.textPrimary)
                Text(date.displayString)
                    .font(.odCaption)
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer(minLength: Spacing.xs)
            Text(daysRemaining == 0 ? LocalizedStringKey("countdown.today") : "countdown.daysLeft \(daysRemaining)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.trailing)
        }
        .odCard()
        .accessibilityElement(children: .combine)
    }
}

/// Memory card for timeline and Home (spec §5.4).
struct MemoryCard: View {
    @Environment(\.palette) private var palette
    let memory: Memory
    var mediaRepository: MediaRepository?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            // Cover: first photo when available, otherwise the theme gradient.
            RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
                .fill(palette.heroGradient)
                .frame(height: 120)
                .overlay {
                    if let mediaRepository, let first = memory.mediaIDs.first {
                        MediaThumbnail(mediaID: first, repository: mediaRepository)
                            .clipShape(RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    if memory.mediaCount > 0 {
                        Label { Text(memory.mediaCount, format: .number) } icon: { Image(systemName: "photo.on.rectangle") }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.textPrimary)
                            .padding(.horizontal, Spacing.xs)
                            .padding(.vertical, Spacing.xxs)
                            .background(.ultraThinMaterial, in: Capsule())
                            .padding(Spacing.xs)
                            .accessibilityLabel(Text("a11y.mediaCount \(memory.mediaCount)"))
                    }
                }
                .accessibilityHidden(memory.mediaCount == 0)

            HStack(alignment: .firstTextBaseline) {
                Text(memory.occurredOn.displayString)
                    .font(.odCaption)
                    .foregroundStyle(palette.textSecondary)
                Spacer()
                if let mood = memory.mood {
                    Text(mood.emoji).accessibilityLabel(Text(mood.titleKey))
                }
            }
            Text(memory.title)
                .font(.odCardTitle)
                .foregroundStyle(palette.textPrimary)
            if !memory.body.isEmpty {
                Text(memory.body)
                    .font(.odBody)
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
            }
        }
        .odCard()
        .accessibilityElement(children: .combine)
    }
}

/// Goal row with completion toggle (spec §5.7).
struct GoalRow: View {
    @Environment(\.palette) private var palette
    @AppStorage(PreferenceKeys.hapticsEnabled) private var hapticsEnabled = true
    let goal: Goal
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: Spacing.sm) {
                Image(systemName: goal.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(goal.isDone ? palette.action : palette.textSecondary)
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(goal.title)
                        .font(.odBody)
                        .foregroundStyle(palette.textPrimary)
                        .strikethrough(goal.isDone, color: palette.textSecondary)
                    Label(goal.category.titleKey, systemImage: goal.category.systemImage)
                        .font(.odCaption)
                        .foregroundStyle(palette.textSecondary)
                }
                Spacer()
            }
            .frame(minHeight: Metrics.minTouch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.success, trigger: goal.isDone) { _, new in hapticsEnabled && new }
        .accessibilityValue(Text(goal.isDone ? LocalizedStringKey("goal.state.done") : LocalizedStringKey("goal.state.open")))
        .accessibilityHint(Text("a11y.goal.toggleHint"))
    }
}

/// One-tap interaction button (spec §5.8) with sending / sent / failed states.
struct InteractionTile: View {
    @Environment(\.palette) private var palette
    let type: InteractionType
    let state: SendState
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: Spacing.xs) {
                ZStack {
                    Circle().fill(palette.blush).frame(width: 52, height: 52)
                    switch state {
                    case .sending:
                        ProgressView().tint(palette.action)
                    case .sent:
                        Image(systemName: "checkmark").font(.title3.weight(.bold)).foregroundStyle(palette.action)
                    case .failed:
                        Image(systemName: "exclamationmark.arrow.circlepath").font(.title3).foregroundStyle(palette.action)
                    case .idle:
                        Image(systemName: type.systemImage).font(.title3).foregroundStyle(palette.action)
                    }
                }
                Text(type.shortTitleKey)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: Metrics.minTouch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled || state == .sending)
        .opacity(isEnabled ? 1 : 0.45)
        .accessibilityLabel(Text(type.titleKey))
        .accessibilityValue(Text(state.accessibilityKey))
    }
}

extension SendState {
    var accessibilityKey: LocalizedStringKey {
        switch self {
        case .idle: ""
        case .sending: "interaction.state.sending"
        case .sent: "interaction.state.sent"
        case .failed: "interaction.state.failed"
        }
    }
}

/// Settings row with icon, title and optional value (spec §5.9).
struct SettingsRow: View {
    @Environment(\.palette) private var palette
    let systemImage: String
    let title: LocalizedStringKey
    var value: LocalizedStringKey?

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: systemImage)
                .font(.body.weight(.medium))
                .foregroundStyle(palette.onAction)
                .frame(width: 30, height: 30)
                .background(palette.action, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityHidden(true)
            Text(title).foregroundStyle(palette.textPrimary)
            Spacer()
            if let value {
                Text(value).foregroundStyle(palette.textSecondary)
            }
        }
        .frame(minHeight: Metrics.minTouch)
    }
}
