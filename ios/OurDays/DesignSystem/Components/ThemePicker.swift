import SwiftUI

/// Grid of theme swatches (spec §3.3). Selection is stored per device by `ThemeStore`.
struct ThemePicker: View {
    @Environment(\.palette) private var palette
    @Binding var selection: ThemeID

    private let columns = [GridItem(.adaptive(minimum: 96), spacing: Spacing.sm)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: Spacing.sm) {
            ForEach(AppTheme.all) { theme in
                Button {
                    selection = theme.id
                } label: {
                    ThemeSwatch(theme: theme, isSelected: selection == theme.id)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(theme.nameKey))
                .accessibilityAddTraits(selection == theme.id ? .isSelected : [])
            }
        }
    }
}

private struct ThemeSwatch: View {
    @Environment(\.palette) private var palette
    let theme: AppTheme
    let isSelected: Bool

    var body: some View {
        let spec = theme.light
        VStack(spacing: Spacing.xs) {
            ZStack {
                RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
                    .fill(Color(uiColor: UIColor(hex: spec.background)))
                HStack(spacing: Spacing.xxs) {
                    Circle().fill(Color(uiColor: UIColor(hex: spec.accent)))
                    Circle().fill(Color(uiColor: UIColor(hex: spec.surface)))
                    Circle().fill(Color(uiColor: UIColor(hex: spec.action)))
                }
                .frame(height: 18)
                .padding(.horizontal, Spacing.sm)
            }
            .frame(height: 64)
            .overlay(
                RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
                    .strokeBorder(isSelected ? palette.action : Color.secondary.opacity(0.2), lineWidth: isSelected ? 3 : 1)
            )
            .overlay(alignment: .topTrailing) {
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(palette.action)
                        .background(Circle().fill(palette.surface))
                        .padding(Spacing.xxs)
                }
            }
            Text(theme.nameKey)
                .font(.caption)
                .foregroundStyle(palette.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
    }
}

#Preview {
    @Previewable @State var selection = ThemeID.ourDays
    ThemePicker(selection: $selection).padding()
}
