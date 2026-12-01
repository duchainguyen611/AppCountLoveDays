import Foundation
import Observation

/// Root flow (spec §4): Splash → Onboarding → Sign in with Apple → couple space → Home.
@MainActor
@Observable
final class SessionStore {
    enum Phase: Equatable {
        case launching
        case onboarding
        case signedOut
        /// Signed in but no couple space yet: create one, join with a code, or use solo.
        case needsSpace
        case ready
    }

    static let onboardingKey = "onboarding.completed"

    private(set) var phase: Phase = .launching
    private(set) var user: AuthUser?

    private let auth: AuthService
    private let coupleRepository: CoupleRepository
    private let defaults: UserDefaults

    init(auth: AuthService, coupleRepository: CoupleRepository, defaults: UserDefaults = .standard) {
        self.auth = auth
        self.coupleRepository = coupleRepository
        self.defaults = defaults
    }

    func start() async {
        guard defaults.bool(forKey: Self.onboardingKey) else {
            phase = .onboarding
            return
        }
        user = await auth.currentUser()
        guard user != nil else {
            phase = .signedOut
            return
        }
        await refreshCouple()
    }

    func completeOnboarding() async {
        defaults.set(true, forKey: Self.onboardingKey)
        await start()
    }

    func didSignIn(_ user: AuthUser) async {
        self.user = user
        await refreshCouple()
    }

    /// Re-reads the active couple after creating a space, pairing or unlinking.
    func refreshCouple() async {
        do {
            phase = try await coupleRepository.activeCouple() == nil ? .needsSpace : .ready
        } catch {
            // Offline / transient: go to the main UI, which shows cached data or a retry state.
            phase = .ready
        }
    }

    func signOut() async {
        try? await auth.signOut()
        user = nil
        phase = .signedOut
    }
}
