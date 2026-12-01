import AuthenticationServices
import SwiftUI

/// Sign in with Apple using the standard control (spec §5.1). Apple ID is never shared with the partner.
struct SignInView: View {
    let auth: AuthService
    let onSignedIn: (AuthUser) async -> Void

    @Environment(\.palette) private var palette
    @Environment(\.colorScheme) private var colorScheme
    @State private var nonce = AppleSignInNonce()
    @State private var isSigningIn = false
    @State private var errorKey: LocalizedStringKey?

    var body: some View {
        VStack(spacing: Spacing.lg) {
            Spacer()
            Image(systemName: "heart.circle.fill")
                .font(.system(size: 96))
                .foregroundStyle(palette.heroGradient)
                .accessibilityHidden(true)
            Text("app.name").font(.odLargeTitle).foregroundStyle(palette.textPrimary)
            Text("app.slogan").font(.system(.body, design: .serif).italic()).foregroundStyle(palette.textSecondary)
            Spacer()

            if isSigningIn {
                ProgressView().frame(height: Metrics.primaryButtonHeight)
            } else {
                SignInWithAppleButton(.signIn) { request in
                    nonce = AppleSignInNonce()
                    request.requestedScopes = [.fullName]
                    request.nonce = nonce.sha256
                } onCompletion: { result in
                    Task { await handle(result) }
                }
                .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
                .frame(height: Metrics.primaryButtonHeight)
                .clipShape(RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
            }

            if let errorKey {
                Text(errorKey).font(.odCaption).foregroundStyle(palette.action).multilineTextAlignment(.center)
            }
            Text("signIn.legal").font(.caption).foregroundStyle(palette.textSecondary).multilineTextAlignment(.center)
        }
        .padding(Spacing.screen)
        .odScreenBackground()
    }

    private func handle(_ result: Result<ASAuthorization, Error>) async {
        errorKey = nil
        switch result {
        case .failure(let error):
            // User cancelled: stay silently on this screen.
            if (error as? ASAuthorizationError)?.code != .canceled { errorKey = "signIn.error" }
        case .success(let authorization):
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let tokenData = credential.identityToken,
                  let idToken = String(data: tokenData, encoding: .utf8) else {
                errorKey = "signIn.error"
                return
            }
            isSigningIn = true
            defer { isSigningIn = false }
            do {
                let user = try await auth.signInWithApple(idToken: idToken, rawNonce: nonce.raw, fullName: credential.fullName)
                await onSignedIn(user)
            } catch {
                errorKey = "signIn.error"
            }
        }
    }
}

#if DEBUG
#Preview { SignInView(auth: InMemoryAuthService()) { _ in } }
#endif
