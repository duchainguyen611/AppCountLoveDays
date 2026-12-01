import LocalAuthentication
import Observation
import SwiftUI

/// Optional local app lock with Face ID / Touch ID, falling back to the device passcode (spec §13).
/// It protects content on this device only — it never replaces backend authentication.
@MainActor
@Observable
final class AppLock {
    static let enabledKey = "security.appLockEnabled"

    private let defaults: UserDefaults
    private(set) var isEnabled: Bool
    private(set) var isLocked: Bool
    /// Covers content in the app switcher snapshot (spec §13 "background snapshot").
    private(set) var isPrivacyCovered = false
    private(set) var lastErrorKey: LocalizedStringKey?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let enabled = defaults.bool(forKey: Self.enabledKey)
        isEnabled = enabled
        isLocked = enabled
    }

    func scenePhaseChanged(_ phase: ScenePhase) {
        switch phase {
        case .background:
            if isEnabled { isLocked = true }
            isPrivacyCovered = isEnabled
        case .inactive:
            isPrivacyCovered = isEnabled
        case .active:
            isPrivacyCovered = false
        @unknown default:
            break
        }
    }

    /// Requires a successful authentication before turning the lock on, so users can't lock themselves out.
    func setEnabled(_ enabled: Bool) async {
        if enabled {
            guard await authenticate(reason: String(localized: "security.lock.enableReason")) else { return }
        }
        isEnabled = enabled
        defaults.set(enabled, forKey: Self.enabledKey)
        if !enabled { isLocked = false }
    }

    func unlock() async {
        if await authenticate(reason: String(localized: "security.lock.unlockReason")) {
            isLocked = false
        }
    }

    private func authenticate(reason: String) async -> Bool {
        lastErrorKey = nil
        let context = LAContext()
        var error: NSError?
        // .deviceOwnerAuthentication = biometrics with passcode fallback.
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            // No passcode on the device: the lock cannot protect anything, so don't trap the user.
            lastErrorKey = "security.lock.unavailable"
            return !isEnabled ? false : true
        }
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        } catch {
            lastErrorKey = "security.lock.failed"
            return false
        }
    }
}

/// Full-screen cover shown while locked or in the app switcher. Reveals nothing.
struct AppLockOverlay: View {
    @Environment(AppLock.self) private var lock
    @Environment(\.palette) private var palette

    var body: some View {
        if lock.isLocked || lock.isPrivacyCovered {
            ZStack {
                palette.background.ignoresSafeArea()
                VStack(spacing: Spacing.lg) {
                    Image(systemName: "lock.heart.fill")
                        .font(.system(size: 64))
                        .foregroundStyle(palette.heroGradient)
                        .accessibilityHidden(true)
                    Text("app.name").font(.odLargeTitle).foregroundStyle(palette.textPrimary)
                    if lock.isLocked && !lock.isPrivacyCovered {
                        Button("security.lock.unlock") { Task { await lock.unlock() } }
                            .buttonStyle(.odPrimary)
                            .frame(maxWidth: 280)
                        if let error = lock.lastErrorKey {
                            Text(error).font(.odCaption).foregroundStyle(palette.textSecondary)
                        }
                    }
                }
                .padding(Spacing.screen)
            }
            .transition(.opacity)
            .task {
                if lock.isLocked && !lock.isPrivacyCovered { await lock.unlock() }
            }
        }
    }
}
