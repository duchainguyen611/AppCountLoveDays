import FirebaseAuth
import FirebaseFunctions
import Foundation

/// Firebase Authentication backed by Sign in with Apple (spec §5.1). One Firebase UID per Apple ID.
final class FirebaseAuthService: AuthService, @unchecked Sendable {
    func currentUser() async -> AuthUser? {
        Auth.auth().currentUser.map { AuthUser(uid: $0.uid, displayName: $0.displayName) }
    }

    func signInWithApple(idToken: String, rawNonce: String, fullName: PersonNameComponents?) async throws -> AuthUser {
        let credential = OAuthProvider.appleCredential(withIDToken: idToken, rawNonce: rawNonce, fullName: fullName)
        let result = try await Auth.auth().signIn(with: credential)
        await PushRegistrar.refresh()
        return AuthUser(uid: result.user.uid, displayName: result.user.displayName)
    }

    func signOut() async throws {
        await PushRegistrar.unregister()
        try Auth.auth().signOut()
    }

    func deleteAccount() async throws {
        await PushRegistrar.unregister()
        _ = try await FirebaseBootstrap.functions().httpsCallable("deleteAccount").call(["confirm": true])
        try? Auth.auth().signOut()
    }
}
