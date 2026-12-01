import SwiftUI
import OurDaysCore

/// Avatar placeholder: initial on a gradient. Real photos arrive with media support (Phase 3).
struct CoupleAvatar: View {
    @Environment(\.palette) private var palette
    let name: String
    var size: CGFloat = 56

    var body: some View {
        Circle()
            .fill(palette.heroGradient)
            .overlay(Circle().strokeBorder(palette.surface, lineWidth: 3))
            .overlay(
                Text(String(name.prefix(1)).uppercased())
                    .font(.system(size: size * 0.4, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
            )
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// Hero counter (spec §5.3): avatars, names, start date, big elapsed-days number and breakdown.
struct LoveCounterView: View {
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(PreferenceKeys.hapticsEnabled) private var hapticsEnabled = true
    @ScaledMetric(relativeTo: .largeTitle) private var counterSize: CGFloat = 72

    let firstName: String
    let secondName: String?
    let startDate: LocalDate
    let elapsedDays: Int
    let breakdown: TogetherBreakdown
    var onTap: (() -> Void)?

    @State private var pulse = false

    var body: some View {
        VStack(spacing: Spacing.sm) {
            HStack(spacing: Spacing.sm) {
                CoupleAvatar(name: firstName)
                Image(systemName: "heart.fill")
                    .font(.title2)
                    .foregroundStyle(palette.accent)
                    .accessibilityHidden(true)
                CoupleAvatar(name: secondName ?? "?")
                    .opacity(secondName == nil ? 0.4 : 1)
            }

            Text(namesLine)
                .font(.headline)
                .foregroundStyle(palette.textPrimary)

            Text("home.counter.since \(startDate.displayString)")
                .font(.subheadline)
                .foregroundStyle(palette.textSecondary)

            Text(elapsedDays, format: .number)
                .font(.odCounter(size: min(counterSize, 96)))
                .foregroundStyle(palette.textPrimary)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .contentTransition(.numericText())
                .scaleEffect(pulse ? 1.06 : 1)

            Text("home.counter.unit")
                .font(.title3.weight(.medium))
                .foregroundStyle(palette.textPrimary)

            Text(breakdown.displayKey)
                .font(.subheadline)
                .foregroundStyle(palette.textSecondary)

            Text("home.counter.tagline")
                .font(.system(.callout, design: .serif).italic())
                .foregroundStyle(palette.textSecondary)
                .padding(.top, Spacing.xxs)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.lg)
        .padding(.horizontal, Spacing.md)
        .background(
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .fill(palette.surface)
                .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).fill(palette.heroGradient))
        )
        .contentShape(Rectangle())
        .onTapGesture {
            guard !reduceMotion else { onTap?(); return }
            withAnimation(Motion.counterTap) { pulse = true }
            withAnimation(Motion.counterTap.delay(0.15)) { pulse = false }
            onTap?()
        }
        .sensoryFeedback(.impact(weight: .light), trigger: pulse) { _, new in hapticsEnabled && new }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("a11y.counter \(elapsedDays) \(startDate.displayString)"))
        .accessibilityAddTraits(.isButton)
    }

    private var namesLine: String {
        if let secondName { return "\(firstName) & \(secondName)" }
        return firstName
    }
}

extension LocalDate {
    /// "30.05.2026" — the format used on Home (spec §5.3).
    var displayString: String {
        String(format: "%02d.%02d.%04d", day, month, year)
    }
}

extension TogetherBreakdown {
    var displayKey: LocalizedStringKey {
        switch (years, months) {
        case (0, 0): "home.breakdown.d \(days)"
        case (0, _): "home.breakdown.md \(months) \(days)"
        default: "home.breakdown.ymd \(years) \(months) \(days)"
        }
    }
}

#if DEBUG
#Preview {
    LoveCounterView(
        firstName: "Bạn", secondName: "Người ấy",
        startDate: LocalDate(isoString: "2026-05-30")!,
        elapsedDays: 185,
        breakdown: TogetherBreakdown(years: 0, months: 6, days: 1)
    )
    .padding()
    .odScreenBackground()
}
#endif
