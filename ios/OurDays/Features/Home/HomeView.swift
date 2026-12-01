import SwiftUI
import OurDaysCore

/// Home (spec §5.3): counter, next milestone, next event, quick interactions, recent memories.
struct HomeView: View {
    @Environment(\.palette) private var palette
    @State private var viewModel: HomeViewModel
    @State private var interactions: InteractionSender
    @State private var showsCounterDetail = false
    @AppStorage("special.enabled") private var specialModeEnabled = true
    private let container: AppContainer
    private let openMemories: () -> Void

    init(container: AppContainer, openMemories: @escaping () -> Void = {}) {
        self.container = container
        _viewModel = State(initialValue: HomeViewModel(container: container))
        _interactions = State(initialValue: InteractionSender(repository: container.interactionRepository))
        self.openMemories = openMemories
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    header
                    content
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, Spacing.lg)
            }
            .odScreenBackground()
            .refreshable { await viewModel.load() }
            .task { await viewModel.load() }
            .onReceive(NotificationCenter.default.publisher(for: .ourDaysContentChanged)) { _ in
                Task { await viewModel.load() }
            }
            .toast($interactions.toast)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showsCounterDetail) {
                if case .content(let content) = viewModel.state {
                    CounterDetailView(content: content)
                        .presentationDetents([.medium, .large])
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text("app.name")
                .font(.odLargeTitle)
                .foregroundStyle(palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text("app.slogan")
                .font(.system(.subheadline, design: .serif).italic())
                .foregroundStyle(palette.textSecondary)
        }
        .padding(.top, Spacing.md)
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingSkeleton(height: 320)
            LoadingSkeleton(height: 76)
            LoadingSkeleton(height: 76)
        case .notSetUp:
            EmptyStateView(
                systemImage: "heart.circle",
                title: "home.notSetUp.title",
                message: "home.notSetUp.message"
            )
            .odCard()
        case .startsInFuture(let days):
            EmptyStateView(
                systemImage: "hourglass",
                title: "home.future.title",
                message: "home.future.message \(days)"
            )
            .odCard()
        case .error(let message):
            ErrorStateView(message: message) { Task { await viewModel.load() } }
                .odCard()
        case .content(let content):
            loaded(content)
        }
    }

    @ViewBuilder
    private func loaded(_ content: HomeViewModel.Content) -> some View {
        if specialModeEnabled, let occasion = content.specialOccasion {
            SpecialOccasionBanner(occasion: occasion)
        }
        LoveCounterView(
            firstName: content.me.displayName,
            secondName: content.partner?.displayName,
            startDate: content.couple.relationshipStartDate,
            elapsedDays: content.elapsedDays,
            breakdown: content.breakdown,
            onTap: { showsCounterDetail = true }
        )

        if !content.isPaired {
            invitePrompt
        }

        CountdownCard(
            systemImage: "flag.fill",
            title: Text(content.nextMilestone.milestone.kind.titleKey),
            date: content.nextMilestone.milestone.date,
            daysRemaining: content.nextMilestone.daysRemaining
        )

        if let next = content.nextEvent {
            CountdownCard(
                systemImage: next.event.kind.systemImage,
                title: Text(verbatim: next.event.title),
                date: next.date,
                daysRemaining: next.daysRemaining
            )
            if let target = Self.startOfDay(next.date), LiveActivityManager.canStart(target: target) {
                Button {
                    LiveActivityManager.start(title: next.event.title, target: target)
                } label: {
                    Label("home.liveActivity", systemImage: "timer")
                }
                .buttonStyle(.odSecondary)
            }
        }

        if FeatureFlags.isVisible(.interactionsBackend) {
            quickInteractions(isPaired: content.isPaired)
        }

        recentMemories(content.recentMemories)
    }

    /// Midnight of an event day in the device timezone (events are date-only).
    private static func startOfDay(_ date: LocalDate) -> Date? {
        var c = DateComponents()
        c.year = date.year
        c.month = date.month
        c.day = date.day
        return Calendar.current.date(from: c)
    }

    private var invitePrompt: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("home.invite.title")
                .font(.odCardTitle)
                .foregroundStyle(palette.textPrimary)
                .accessibilityIdentifier("home.invite.title")
            Text("home.invite.message")
                .font(.odBody)
                .foregroundStyle(palette.textSecondary)
            if FeatureFlags.isVisible(.pairing) {
                NavigationLink {
                    CreateInviteView(container: container) { await viewModel.load() }
                } label: {
                    Text("home.invite.cta")
                }
                .buttonStyle(.odPrimary)
            }
        }
        .odCard()
    }

    private func quickInteractions(isPaired: Bool) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("home.sendLove")
                .font(.odCardTitle)
                .foregroundStyle(palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: Spacing.xs) {
                ForEach(InteractionType.quickActions, id: \.self) { type in
                    InteractionTile(type: type, state: interactions.state(for: type), isEnabled: isPaired) {
                        Task { await interactions.send(type, isPaired: isPaired) }
                    }
                }
            }
        }
        .odCard()
    }

    @ViewBuilder
    private func recentMemories(_ memories: [Memory]) -> some View {
        HStack {
            Text("home.recent")
                .font(.odCardTitle)
                .foregroundStyle(palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button("common.seeAll", action: openMemories)
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: Metrics.minTouch)
        }
        .padding(.top, Spacing.xs)

        if memories.isEmpty {
            EmptyStateView(systemImage: "sparkles", title: "memories.empty.title")
                .odCard()
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: Spacing.sm) {
                    ForEach(memories) { memory in
                        MemoryCard(memory: memory, mediaRepository: container.mediaRepository).frame(width: 260)
                    }
                }
                .padding(.vertical, Spacing.xs)
            }
            .scrollClipDisabled()
        }
    }
}

extension MilestoneKind {
    var titleKey: LocalizedStringKey {
        switch self {
        case .days(let n): "milestone.days \(n)"
        case .anniversary(let years): "milestone.anniversary \(years)"
        }
    }
}

/// Detail opened by tapping the counter.
private struct CounterDetailView: View {
    @Environment(\.palette) private var palette
    let content: HomeViewModel.Content

    var body: some View {
        let calculator = MilestoneCalculator(startDate: content.couple.relationshipStartDate)
        let today = content.couple.relationshipStartDate.adding(days: content.elapsedDays)
        NavigationStack {
            List {
                Section {
                    LabeledContent("counter.detail.start", value: content.couple.relationshipStartDate.displayString)
                    LabeledContent("counter.detail.days") { Text(content.elapsedDays, format: .number) }
                    LabeledContent("counter.detail.breakdown") { Text(content.breakdown.displayKey) }
                } footer: {
                    Text("counter.detail.convention")
                }
                Section("counter.detail.upcoming") {
                    ForEach(calculator.upcoming(onOrAfter: today, limit: 2), id: \.self) { item in
                        LabeledContent {
                            Text(item.daysRemaining == 0 ? LocalizedStringKey("countdown.today") : "countdown.daysLeft \(item.daysRemaining)")
                        } label: {
                            VStack(alignment: .leading) {
                                Text(item.milestone.kind.titleKey)
                                Text(item.milestone.date.displayString)
                                    .font(.caption)
                                    .foregroundStyle(palette.textSecondary)
                            }
                        }
                    }
                }
            }
            .odScreenBackground()
            .navigationTitle("counter.detail.title")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

#if DEBUG
#Preview("Home") {
    HomeView(container: .preview)
}

#Preview("Home – solo") {
    HomeView(container: .sample(couple: SampleData.soloCouple))
}
#endif
