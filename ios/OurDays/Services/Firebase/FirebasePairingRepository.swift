import FirebaseAuth
import FirebaseFirestore
import FirebaseFunctions
import Foundation
import OurDaysCore

/// Calls the pairing Cloud Functions. The client never writes membership itself (spec §11.1 step 5).
final class FirebasePairingRepository: PairingRepository, @unchecked Sendable {
    private let functions: Functions
    private let db: Firestore

    init(functions: Functions = FirebaseBootstrap.functions(), db: Firestore = .firestore()) {
        self.functions = functions
        self.db = db
    }

    // MARK: Callables

    func createCoupleSpace(displayName: String, startDate: LocalDate, timeZoneIdentifier: String, name: String) async throws -> String {
        let data = try await call("createCoupleSpace", [
            "displayName": displayName,
            "relationshipStartDate": startDate.isoString,
            "timezone": timeZoneIdentifier,
            "name": name,
        ])
        guard let id = data["coupleId"] as? String else { throw PairingFailure(.unknown) }
        return id
    }

    func createInvite() async throws -> InviteTicket {
        let data = try await call("createInvite", [:])
        guard let inviteID = data["inviteId"] as? String,
              let code = data["code"] as? String,
              let token = data["token"] as? String,
              let expires = (data["expiresAt"] as? String).flatMap(Self.parseDate) else { throw PairingFailure(.unknown) }
        return InviteTicket(inviteID: inviteID, code: code, token: token, expiresAt: expires)
    }

    func cancelInvite(id: String) async throws {
        _ = try await call("cancelInvite", ["inviteId": id])
    }

    func previewInvite(_ secret: InviteSecret) async throws -> InvitePreview {
        let data = try await call("previewInvite", Self.payload(secret))
        guard let inviteID = data["inviteId"] as? String,
              let start = (data["relationshipStartDate"] as? String).flatMap(LocalDate.init(isoString:)),
              let expires = (data["expiresAt"] as? String).flatMap(Self.parseDate) else { throw PairingFailure(.unknown) }
        return InvitePreview(
            inviteID: inviteID,
            issuerDisplayName: data["issuerDisplayName"] as? String ?? "",
            coupleName: data["coupleName"] as? String ?? "",
            relationshipStartDate: start,
            expiresAt: expires,
            requesterHasSoloSpace: data["requesterHasSoloSpace"] as? Bool ?? false
        )
    }

    func requestPair(_ secret: InviteSecret, acknowledgeSoloArchive: Bool) async throws -> String {
        var payload = Self.payload(secret)
        payload["acknowledgeSoloArchive"] = acknowledgeSoloArchive
        let data = try await call("requestPair", payload)
        guard let id = data["requestId"] as? String else { throw PairingFailure(.unknown) }
        return id
    }

    func cancelPairRequest(id: String) async throws { _ = try await call("cancelPairRequest", ["requestId": id]) }
    func approvePair(requestID: String) async throws { _ = try await call("approvePair", ["requestId": requestID]) }
    func rejectPair(requestID: String) async throws { _ = try await call("rejectPair", ["requestId": requestID]) }
    func unlinkCouple() async throws { _ = try await call("unlinkCouple", [:]) }

    // MARK: Listeners (rules allow reading only my own requests; queries match the rules)

    func incomingRequests() -> AsyncStream<[PairRequest]> {
        AsyncStream { continuation in
            guard let uid = Auth.auth().currentUser?.uid else {
                continuation.finish()
                return
            }
            let registration = db.collection("pairRequests")
                .whereField("issuerId", isEqualTo: uid)
                .whereField("status", isEqualTo: "pending")
                .addSnapshotListener { snapshot, _ in
                    guard let snapshot else { return }
                    let requests = snapshot.documents.compactMap { doc -> PairRequest? in
                        let data = doc.data()
                        guard let expires = (data["expiresAt"] as? Timestamp)?.dateValue() else { return nil }
                        return PairRequest(
                            id: doc.documentID,
                            requesterDisplayName: data["requesterDisplayName"] as? String ?? "",
                            status: .pending,
                            expiresAt: expires
                        )
                    }
                    continuation.yield(requests)
                }
            continuation.onTermination = { _ in registration.remove() }
        }
    }

    func requestStatus(id: String) -> AsyncStream<PairRequestStatus> {
        AsyncStream { continuation in
            let registration = db.collection("pairRequests").document(id).addSnapshotListener { snapshot, _ in
                guard let raw = snapshot?.data()?["status"] as? String,
                      let status = PairRequestStatus(rawValue: raw) else { return }
                continuation.yield(status)
                if status != .pending { continuation.finish() }
            }
            continuation.onTermination = { _ in registration.remove() }
        }
    }

    // MARK: Helpers

    private func call(_ name: String, _ data: [String: Any]) async throws -> [String: Any] {
        do {
            let result = try await functions.httpsCallable(name).call(data)
            return result.data as? [String: Any] ?? [:]
        } catch let error as NSError where error.domain == FunctionsErrorDomain {
            let details = error.userInfo[FunctionsErrorDetailsKey] as? [String: Any]
            switch FunctionsErrorCode(rawValue: error.code) {
            case .unauthenticated: throw PairingFailure(.unauthenticated)
            case .unavailable, .deadlineExceeded: throw PairingFailure(.offline)
            default: throw PairingFailure(serverReason: details?["reason"] as? String)
            }
        } catch let error as NSError where error.domain == NSURLErrorDomain {
            throw PairingFailure(.offline)
        }
    }

    private static func payload(_ secret: InviteSecret) -> [String: Any] {
        switch secret {
        case .code(let code): ["code": code]
        case .token(let token): ["token": token]
        }
    }

    private static func parseDate(_ iso: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: iso) ?? ISO8601DateFormatter().date(from: iso)
    }
}
