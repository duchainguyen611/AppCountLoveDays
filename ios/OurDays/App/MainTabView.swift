import SwiftUI

enum AppTab: String, CaseIterable, Hashable {
    case home, memories, us, profile

    var titleKey: LocalizedStringKey {
        switch self {
        case .home: "tab.home"
        case .memories: "tab.memories"
        case .us: "tab.us"
        case .profile: "tab.profile"
        }
    }

    var systemImage: String {
        switch self {
        case .home: "heart.text.square"
        case .memories: "photo.stack"
        case .us: "person.2"
        case .profile: "person.crop.circle"
        }
    }
}

/// Bottom navigation: Home · Memories · + · Us · Profile (spec §4).
/// "+" is an action that opens the Create sheet — it is not a tab and does not change selection.
/// Each tab owns its NavigationStack; `TabView` keeps their state when switching.
struct MainTabView: View {
    let container: AppContainer
    @Environment(\.palette) private var palette
    @State private var selection: AppTab = .home
    @State private var isCreateSheetPresented = false
    @State private var received: ReceivedInteraction?
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $selection) {
            HomeView(container: container, openMemories: { selection = .memories })
                .tag(AppTab.home)
                .toolbar(.hidden, for: .tabBar)
            MemoriesView(container: container)
                .tag(AppTab.memories)
                .toolbar(.hidden, for: .tabBar)
            UsView(container: container)
                .tag(AppTab.us)
                .toolbar(.hidden, for: .tabBar)
            ProfileView(container: container)
                .tag(AppTab.profile)
                .toolbar(.hidden, for: .tabBar)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OurDaysTabBar(selection: $selection) { isCreateSheetPresented = true }
        }
        // iOS has no guaranteed daily background run: re-plan local notifications whenever we are active.
        .task { await NotificationCoordinator(container: container).refresh() }
        .onReceive(NotificationCenter.default.publisher(for: .ourDaysOpenInbox)) { note in
            selection = .us
            if let raw = note.userInfo?["type"] as? String, let type = InteractionType(rawValue: raw) {
                received = ReceivedInteraction(type: type)
            }
        }
        .fullScreenCover(item: $received) { item in
            InteractionReceivedView(type: item.type, container: container)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await NotificationCoordinator(container: container).refresh() } }
        }
        .sheet(isPresented: $isCreateSheetPresented) {
            CreateSheet(container: container)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }
}

private struct OurDaysTabBar: View {
    @Environment(\.palette) private var palette
    @Binding var selection: AppTab
    let onCreate: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            item(.home)
            item(.memories)
            Button(action: onCreate) {
                Image(systemName: "plus")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(palette.onAction)
                    .frame(width: 56, height: 56)
                    .background(palette.action, in: Circle())
                    .shadow(color: palette.action.opacity(0.35), radius: 8, y: 4)
            }
            .frame(maxWidth: .infinity)
            .accessibilityLabel(Text("tab.create"))
            .accessibilityIdentifier("tab.create")
            item(.us)
            item(.profile)
        }
        .padding(.horizontal, Spacing.xs)
        .padding(.top, Spacing.xs)
        .background(.regularMaterial)
        .overlay(alignment: .top) { Divider().opacity(0.4) }
    }

    private func item(_ tab: AppTab) -> some View {
        let isSelected = selection == tab
        return Button {
            withAnimation(Motion.tabChange) { selection = tab }
        } label: {
            VStack(spacing: Spacing.xxs) {
                Image(systemName: tab.systemImage)
                    .font(.title3)
                    .symbolVariant(isSelected ? .fill : .none)
                Text(tab.titleKey)
                    .font(.caption2.weight(isSelected ? .semibold : .regular))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(isSelected ? palette.action : palette.textSecondary)
            .frame(maxWidth: .infinity, minHeight: Metrics.minTouch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
        .accessibilityIdentifier("tab.\(tab.rawValue)")
    }
}

#if DEBUG
#Preview("Paired") {
    MainTabView(container: .preview)
        .environment(ThemeStore())
}

#Preview("Dark") {
    MainTabView(container: .preview)
        .environment(ThemeStore())
        .preferredColorScheme(.dark)
}
#endif
