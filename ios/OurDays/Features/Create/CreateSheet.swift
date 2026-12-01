import SwiftUI

/// Create bottom sheet (spec §5.5). Love letter is V2 and hidden; unfinished V1 editors
/// are hidden in Release and shown as "coming soon" in Debug.
struct CreateSheet: View {
    let container: AppContainer
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss

    private struct Option: Identifiable {
        let feature: Feature
        let systemImage: String
        let titleKey: LocalizedStringKey
        var id: Feature { feature }
    }

    private let options: [Option] = [
        Option(feature: .memoryEditor, systemImage: "heart.text.square", titleKey: "create.memory"),
        Option(feature: .mediaUpload, systemImage: "photo.on.rectangle.angled", titleKey: "create.media"),
        Option(feature: .eventEditor, systemImage: "calendar.badge.plus", titleKey: "create.event"),
        Option(feature: .goalEditor, systemImage: "target", titleKey: "create.goal"),
        Option(feature: .loveLetter, systemImage: "envelope.fill", titleKey: "create.letter"),
        Option(feature: .journal, systemImage: "book.closed", titleKey: "create.journal"),
    ]

    private let columns = [GridItem(.adaptive(minimum: 140), spacing: Spacing.sm)]

    var body: some View {
        NavigationStack {
            ScrollView {
                let visible = options.filter { FeatureFlags.isVisible($0.feature) }
                if visible.isEmpty {
                    EmptyStateView(systemImage: "sparkles", title: "create.empty")
                } else {
                    LazyVGrid(columns: columns, spacing: Spacing.sm) {
                        ForEach(visible) { option in
                            NavigationLink {
                                destination(for: option)
                            } label: {
                                tile(option)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(Spacing.screen)
                }
            }
            .odScreenBackground()
            .navigationTitle("create.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.close") { dismiss() }
                        .accessibilityIdentifier("create.close")
                }
            }
        }
    }

    @ViewBuilder
    private func destination(for option: Option) -> some View {
        if FeatureFlags.isEnabled(option.feature) {
            switch option.feature {
            case .memoryEditor, .mediaUpload: MemoryEditorView(container: container)
            case .journal: MemoryEditorView(container: container, type: .journal)
            case .eventEditor: EventEditorView(container: container)
            case .goalEditor: GoalEditorView(container: container)
            default: ComingSoonView(title: option.titleKey, phase: option.feature.phase)
            }
        } else {
            ComingSoonView(title: option.titleKey, phase: option.feature.phase)
        }
    }

    private func tile(_ option: Option) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Image(systemName: option.systemImage)
                .font(.title2)
                .foregroundStyle(palette.action)
                .accessibilityHidden(true)
            Text(option.titleKey)
                .font(.odCardTitle)
                .foregroundStyle(palette.textPrimary)
            if !FeatureFlags.isEnabled(option.feature) {
                Text("common.comingSoon")
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
        .odCard()
    }
}

#if DEBUG
#Preview {
    Color.clear.sheet(isPresented: .constant(true)) { CreateSheet(container: .preview) }
}
#endif
