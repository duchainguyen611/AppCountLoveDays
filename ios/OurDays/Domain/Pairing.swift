import Foundation
import OurDaysCore

// Pairing & authentication domain (spec §5.2, §11). Mirrors the Cloud Functions contract in
// firebase/functions/src/pairing — reasons below match `PairingReason` there.

struct AuthUser: Equatable, Sendable {
    let uid: String
    var displayName: String?
}

protocol AuthService: Sendable {
    func currentUser() async -> AuthUser?
    /// Sign in with Apple ID token + the raw nonce used for the request.
    func signInWithApple(idToken: String, rawNonce: String, fullName: PersonNameComponents?) async throws -> AuthUser
    func signOut() async throws
    /// Deletes the account and personal data server-side (App Store requirement), then signs out.
    func deleteAccount() async throws
}

enum PairingFailureReason: String, Sendable {
    case invalidInput = "invalid-input"
    case invalidStartDate = "invalid-start-date"
    case invalidTimezone = "invalid-timezone"
    case alreadyHasSpace = "already-has-space"
    case noCouple = "no-couple"
    case alreadyPaired = "already-paired"
    case notPaired = "not-paired"
    case inviteNotFound = "invite-not-found"
    case inviteExpired = "invite-expired"
    case inviteUsed = "invite-used"
    case selfPair = "self-pair"
    case soloSpaceExists = "solo-space-exists"
    case issuerUnavailable = "issuer-unavailable"
    case requesterUnavailable = "requester-unavailable"
    case requestNotFound = "request-not-found"
    case requestExpired = "request-expired"
    case requestClosed = "request-closed"
    case notIssuer = "not-issuer"
    case notRequester = "not-requester"
    case rateLimited = "rate-limited"
    case codeCollision = "code-collision"
    case unauthenticated
    case offline
    case unknown
}

struct PairingFailure: Error, Equatable, Sendable {
    let reason: PairingFailureReason

    init(_ reason: PairingFailureReason) { self.reason = reason }

    /// Maps the `reason` string returned in callable error details.
    init(serverReason: String?) {
        reason = serverReason.flatMap(PairingFailureReason.init(rawValue:)) ?? .unknown
    }
}

struct InviteTicket: Equatable, Sendable {
    let inviteID: String
    let code: String
    let token: String
    let expiresAt: Date

    /// Payload encoded in the QR code. Universal links can replace this once a domain is configured.
    var qrPayload: String { "ourdays://pair?t=\(token)" }
}

enum InviteSecret: Equatable, Sendable {
    case code(String)
    case token(String)

    static let codeLength = 6
    static let codeAlphabet = Set("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")

    /// Same normalization as the backend: uppercase, strip spaces and dashes.
    static func normalizedCode(_ input: String) -> String? {
        let value = input.uppercased().filter { $0 != " " && $0 != "-" }
        guard value.count == codeLength, value.allSatisfy({ codeAlphabet.contains($0) }) else { return nil }
        return value
    }

    /// Parses a scanned QR payload `ourdays://pair?t=<token>`.
    static func fromQRPayload(_ payload: String) -> InviteSecret? {
        guard let components = URLComponents(string: payload),
              components.scheme == "ourdays", components.host == "pair",
              let token = components.queryItems?.first(where: { $0.name == "t" })?.value,
              token.count == 43 else { return nil }
        return .token(token)
    }
}

struct InvitePreview: Equatable, Sendable {
    let inviteID: String
    let issuerDisplayName: String
    let coupleName: String
    let relationshipStartDate: LocalDate
    let expiresAt: Date
    /// The requester already owns a solo space; it will be archived (not merged) on approval.
    let requesterHasSoloSpace: Bool
}

enum PairRequestStatus: String, Sendable {
    case pending, approved, rejected, cancelled
}

struct PairRequest: Identifiable, Equatable, Sendable {
    let id: String
    let requesterDisplayName: String
    let status: PairRequestStatus
    let expiresAt: Date
}

protocol PairingRepository: Sendable {
    func createCoupleSpace(displayName: String, startDate: LocalDate, timeZoneIdentifier: String, name: String) async throws -> String
    func createInvite() async throws -> InviteTicket
    func cancelInvite(id: String) async throws
    func previewInvite(_ secret: InviteSecret) async throws -> InvitePreview
    func requestPair(_ secret: InviteSecret, acknowledgeSoloArchive: Bool) async throws -> String
    func cancelPairRequest(id: String) async throws
    func approvePair(requestID: String) async throws
    func rejectPair(requestID: String) async throws
    func unlinkCouple() async throws

    /// Issuer side: pending requests on my invites (realtime).
    func incomingRequests() -> AsyncStream<[PairRequest]>
    /// Requester side: status of my request (realtime).
    func requestStatus(id: String) -> AsyncStream<PairRequestStatus>
}
