import Foundation
import FirebaseAppCheck
import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import FirebaseFunctions

/// Configures Firebase only when `GoogleService-Info.plist` is bundled (owner-provided, never committed).
/// Without it, the app runs on in-memory repositories (spec §18: no fake production data).
enum FirebaseBootstrap {
    /// Must match the region in firebase/functions/src/index.ts.
    static let functionsRegion = "asia-southeast1"

    static var isConfigurationAvailable: Bool {
        Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil
    }

    /// Debug launch argument to talk to the local Firebase Emulator Suite.
    static var usesEmulator: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-useFirebaseEmulator")
        #else
        false
        #endif
    }

    private static var didConfigure = false

    @MainActor
    static func configureIfAvailable() -> Bool {
        guard isConfigurationAvailable else { return false }
        guard !didConfigure else { return true }
        didConfigure = true

        #if DEBUG
        AppCheck.setAppCheckProviderFactory(AppCheckDebugProviderFactory())
        #else
        AppCheck.setAppCheckProviderFactory(AppAttestFactory())
        #endif

        FirebaseApp.configure()

        if usesEmulator {
            let host = "localhost"
            Auth.auth().useEmulator(withHost: host, port: 9099)
            functions().useEmulator(withHost: host, port: 5001)
            let settings = Firestore.firestore().settings
            settings.host = "\(host):8080"
            settings.isSSLEnabled = false
            settings.cacheSettings = MemoryCacheSettings()
            Firestore.firestore().settings = settings
        }
        return true
    }

    static func functions() -> Functions {
        Functions.functions(region: functionsRegion)
    }
}

/// App Attest in release builds (requires the App Attest capability on the App ID).
private final class AppAttestFactory: NSObject, AppCheckProviderFactory {
    func createProvider(with app: FirebaseApp) -> AppCheckProvider? {
        AppAttestProvider(app: app)
    }
}
