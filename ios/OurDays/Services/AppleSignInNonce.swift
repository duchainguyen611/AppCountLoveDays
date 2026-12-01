import CryptoKit
import Foundation
import Security

/// Nonce for Sign in with Apple → Firebase: the SHA-256 hash goes to Apple, the raw value to Firebase.
struct AppleSignInNonce {
    let raw: String
    var sha256: String {
        SHA256.hash(data: Data(raw.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    init(length: Int = 32) {
        let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var bytes = [UInt8](repeating: 0, count: length)
        let status = SecRandomCopyBytes(kSecRandomDefault, length, &bytes)
        precondition(status == errSecSuccess, "Unable to generate nonce")
        raw = String(bytes.map { charset[Int($0) % charset.count] })
    }
}
