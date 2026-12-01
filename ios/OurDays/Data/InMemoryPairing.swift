import Foundation
import OurDaysCore

// In-memory auth & pairing used when Firebase is not configured (Debug, previews, tests).
// The real rules live in Cloud Functions; this only simulates the happy path and a few errors.

actor InMemoryAuthService: AuthService {
    private var user: AuthUser?

    init(user: AuthUser? = nil) { self.user = user }

    func currentUser() async -> AuthUser? { user }

    func signInWithApple(idToken: String, rawNonce: String, fullName: PersonNameComponents?) async throws -> AuthUser {
        let name = fullName.flatMap { PersonNameComponentsFormatter.localizedString(from: $0, style: .short) }
        let signedIn = AuthUser(uid: "local_user", displayName: name)
        user = signedIn
        return signedIn
    }

    func signOut() async throws { user = nil }
    func deleteAccount() async throws { user = nil }
}

actor InMemoryPairingRepository: PairingRepository {
    private(set) var spaceCreated = false
    private(set) var unlinked = false
    private var invite: InviteTicket?
    private let clock: AppClock

    init(clock: AppClock = SystemClock()) { self.clock = clock }

    func createCoupleSpace(displayName: String, startDate: LocalDate, timeZoneIdentifier: String, name: String) async throws -> String {
        guard TimeZone(identifier: timeZoneIdentifier) != nil else { throw PairingFailure(.invalidTimezone) }
        spaceCreated = true
        return "local_couple"
    }

    func createInvite() async throws -> InviteTicket {
        let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        let code = String((0..<6).map { _ in alphabet.randomElement()! })
        let token = String((0..<43).map { _ in Array("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_").randomElement()! })
        let ticket = InviteTicket(inviteID: UUID().uuidString, code: code, token: token, expiresAt: clock.now.addingTimeInterval(15 * 60))
        invite = ticket
        return ticket
    }

    func cancelInvite(id: String) async throws { invite = nil }

    func previewInvite(_ secret: InviteSecret) async throws -> InvitePreview {
        if case .code(let code) = secret, code == invite?.code { throw PairingFailure(.selfPair) }
        return InvitePreview(
            inviteID: "demo_invite",
            issuerDisplayName: "Người ấy",
            coupleName: "Our little world",
            relationshipStartDate: LocalDate(isoString: "2026-05-30")!,
            expiresAt: clock.now.addingTimeInterval(15 * 60),
            requesterHasSoloSpace: spaceCreated
        )
    }

    func requestPair(_ secret: InviteSecret, acknowledgeSoloArchive: Bool) async throws -> String {
        if spaceCreated && !acknowledgeSoloArchive { throw PairingFailure(.soloSpaceExists) }
        return "demo_request"
    }

    func cancelPairRequest(id: String) async throws {}
    func approvePair(requestID: String) async throws {}
    func rejectPair(requestID: String) async throws {}
    func unlinkCouple() async throws { unlinked = true }

    nonisolated func incomingRequests() -> AsyncStream<[PairRequest]> {
        AsyncStream { continuation in continuation.yield([]) }
    }

    nonisolated func requestStatus(id: String) -> AsyncStream<PairRequestStatus> {
        AsyncStream { continuation in
            continuation.yield(.pending)
            Task {
                try? await Task.sleep(for: .seconds(2))
                continuation.yield(.approved)
                continuation.finish()
            }
        }
    }
}
