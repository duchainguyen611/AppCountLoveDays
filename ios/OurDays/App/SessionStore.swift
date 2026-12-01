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
    /// Pairing link opened from outside the app; consumed by the join screen.
    var pendingInvitePayload: String?

    private let auth: AuthService
    private let coupleRepository: CoupleRepository
    private let defaults: UserDefaults
    private let clearsDeviceData: Bool

    init(auth: AuthService, coupleRepository: CoupleRepository, defaults: UserDefaults = .standard, clearsDeviceData: Bool = false) {
        self.auth = auth
        self.coupleRepository = coupleRepository
        self.defaults = defaults
        self.clearsDeviceData = clearsDeviceData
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
            let hasCouple = try await coupleRepository.activeCouple() != nil
            if !hasCouple && clearsDeviceData { WidgetSync.clear() }
            phase = hasCouple ? .ready : .needsSpace
        } catch {
            // Offline / transient: go to the main UI, which shows cached data or a retry state.
            phase = .ready
        }
    }

    func signOut() async {
        try? await auth.signOut()
        finishSignOut()
    }

    func deleteAccount() async throws {
        try await auth.deleteAccount()
        finishSignOut()
    }

    private func finishSignOut() {
        clearDeviceData()
        user = nil
        phase = .signedOut
    }

    /// Removes this device's copies of shared data: widget snapshot and scheduled reminders (spec §11.3).
    private func clearDeviceData() {
        guard clearsDeviceData else { return }
        WidgetSync.clear()
        LocalNotificationScheduler().removeAll()
    }

    /// ourdays://pair?t=<token> from the Camera app or a shared link (spec §11.1).
    func handle(url: URL) {
        guard InviteSecret.fromQRPayload(url.absoluteString) != nil else { return }
        pendingInvitePayload = url.absoluteString
    }
}
