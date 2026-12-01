import SwiftUI
import OurDaysCore

/// Us (spec §5.8, §5.7): shared profile, interactions, goals, inbox.
struct UsView: View {
    @Environment(\.palette) private var palette
    @State private var viewModel: UsViewModel
    @State private var interactions: InteractionSender

    private let columns = [GridItem(.adaptive(minimum: 96), spacing: Spacing.sm)]

    private let container: AppContainer
    @State private var showsGoalEditor = false

    init(container: AppContainer) {
        self.container = container
        _viewModel = State(initialValue: UsViewModel(container: container))
        _interactions = State(initialValue: InteractionSender(repository: container.interactionRepository))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    switch viewModel.state {
                    case .idle, .loading:
                        LoadingSkeleton(height: 140)
                        LoadingSkeleton(height: 220)
                    case .empty:
                        EmptyStateView(systemImage: "person.2", title: "home.notSetUp.title", message: "home.notSetUp.message")
                    case .error(let message):
                        ErrorStateView(message: message) { Task { await viewModel.load() } }
                    case .content(let content):
                        profileCard(content)
                        if FeatureFlags.isVisible(.interactionsBackend) {
                            interactionsCard(isPaired: content.isPaired)
                        }
                        goalsCard
                        if FeatureFlags.isVisible(.loveLetter) {
                            MoreTogetherSection(container: container)
                        }
                        if FeatureFlags.isVisible(.inbox) {
                            NavigationLink {
                                InboxView(items: content.inbox)
                            } label: {
                                SettingsRow(systemImage: "tray.full", title: "inbox.title")
                                    .odCard(padding: Spacing.sm)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, Spacing.lg)
            }
            .odScreenBackground()
            .navigationTitle("tab.us")
            .task { await viewModel.load() }
            .onReceive(NotificationCenter.default.publisher(for: .ourDaysContentChanged)) { _ in
                Task { await viewModel.load() }
            }
            .refreshable { await viewModel.load() }
            .toast($interactions.toast)
            .toast($viewModel.toast)
            .sheet(isPresented: $showsGoalEditor) {
                NavigationStack { GoalEditorView(container: container) }
            }
        }
    }

    private func profileCard(_ content: UsViewModel.Content) -> some View {
        HStack(spacing: Spacing.md) {
            HStack(spacing: -12) {
                CoupleAvatar(name: content.me.displayName, size: 52)
                CoupleAvatar(name: content.partner?.displayName ?? "?", size: 52)
            }
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(verbatim: content.couple.name)
                    .font(.odEmotionalTitle)
                    .foregroundStyle(palette.textPrimary)
                if let days = content.elapsedDays {
                    Text("us.daysTogether \(days)")
                        .font(.subheadline)
                        .foregroundStyle(palette.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .odCard()
        .accessibilityElement(children: .combine)
    }

    private func interactionsCard(isPaired: Bool) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("home.sendLove")
                .font(.odCardTitle)
                .foregroundStyle(palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if !isPaired {
                Text("error.notPaired")
                    .font(.odCaption)
                    .foregroundStyle(palette.textSecondary)
            }
            LazyVGrid(columns: columns, spacing: Spacing.sm) {
                ForEach(InteractionType.allCases, id: \.self) { type in
                    InteractionTile(type: type, state: interactions.state(for: type), isEnabled: isPaired) {
                        Task { await interactions.send(type, isPaired: isPaired) }
                    }
                }
            }
        }
        .odCard()
    }

    private var goalsCard: some View {
        let progress = viewModel.progress
        return VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack {
                Text("goal.title")
                    .font(.odCardTitle)
                    .foregroundStyle(palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if !progress.isEmpty {
                    Text("goal.progress \(progress.completed) \(progress.total)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.textSecondary)
                }
                Button { showsGoalEditor = true } label: {
                    Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(palette.action)
                }
                .frame(minWidth: Metrics.minTouch, minHeight: Metrics.minTouch)
                .accessibilityLabel(Text("create.goal"))
            }

            if let fraction = progress.fraction {
                ProgressView(value: fraction)
                    .tint(palette.action)
                    .accessibilityHidden(true)
                Picker("goal.filter.label", selection: $viewModel.goalFilter) {
                    ForEach(UsViewModel.GoalFilter.allCases) { Text($0.titleKey).tag($0) }
                }
                .pickerStyle(.segmented)

                ForEach(viewModel.filteredGoals) { goal in
                    GoalRow(goal: goal) { Task { await viewModel.toggle(goal) } }
                }
                if viewModel.lastToggledGoalID != nil {
                    Button("common.undo") { Task { await viewModel.undoLastToggle() } }
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: Metrics.minTouch)
                }
            } else {
                // 0 goals: empty state, never "0%" (spec §5.7).
                EmptyStateView(systemImage: "target", title: "goal.empty.title", message: "goal.empty.message")
            }
        }
        .odCard()
    }
}

/// Interactions received by this account. No online / seen / activity information (spec §1, §5.8).
struct InboxView: View {
    @Environment(\.palette) private var palette
    let items: [Interaction]

    var body: some View {
        List {
            if items.isEmpty {
                EmptyStateView(systemImage: "tray", title: "inbox.empty")
                    .listRowBackground(Color.clear)
            }
            ForEach(items) { item in
                HStack(spacing: Spacing.sm) {
                    Image(systemName: item.type.systemImage)
                        .foregroundStyle(palette.action)
                        .frame(width: Metrics.minTouch, height: Metrics.minTouch)
                        .background(palette.blush, in: Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.type.titleKey)
                            .foregroundStyle(palette.textPrimary)
                        Text(item.createdAt, format: .dateTime.day().month().hour().minute())
                            .font(.caption)
                            .foregroundStyle(palette.textSecondary)
                    }
                }
                .listRowBackground(palette.surface)
                .accessibilityElement(children: .combine)
            }
        }
        .odScreenBackground()
        .navigationTitle("inbox.title")
    }
}

#if DEBUG
#Preview {
    UsView(container: .preview)
}
#endif
