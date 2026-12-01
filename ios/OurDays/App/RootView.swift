import SwiftUI

/// Routes between onboarding, sign-in, couple-space setup and the main tabs.
struct RootView: View {
    let container: AppContainer
    @State private var session: SessionStore

    init(container: AppContainer) {
        self.container = container
        _session = State(initialValue: SessionStore(auth: container.authService, coupleRepository: container.coupleRepository, clearsDeviceData: container.isLive))
    }

    var body: some View {
        Group {
            switch session.phase {
            case .launching:
                SplashView()
            case .onboarding:
                OnboardingView { Task { await session.completeOnboarding() } }
            case .signedOut:
                SignInView(auth: container.authService) { user in await session.didSignIn(user) }
            case .needsSpace:
                SpaceChoiceView(container: container) { await session.refreshCouple() }
            case .ready:
                MainTabView(container: container)
            }
        }
        .overlay { AppLockOverlay() }
        .environment(session)
        .environment(appLock)
        .animation(.easeInOut(duration: 0.3), value: session.phase)
        .task {
            if container.isLive { WatchSync.shared.start(interactions: container.interactionRepository) }
            await session.start()
        }
        .onOpenURL { session.handle(url: $0) }
        .onChange(of: scenePhase) { _, phase in appLock.scenePhaseChanged(phase) }
    }

    @State private var appLock = AppLock()
    @Environment(\.scenePhase) private var scenePhase
}

/// In-app splash after the static launch screen (spec §5.1).
struct SplashView: View {
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: Spacing.sm) {
            Image(systemName: "heart.fill")
                .font(.system(size: 64))
                .foregroundStyle(palette.heroGradient)
                .accessibilityHidden(true)
            Text("app.name").font(.odLargeTitle).foregroundStyle(palette.textPrimary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.background.ignoresSafeArea())
    }
}
