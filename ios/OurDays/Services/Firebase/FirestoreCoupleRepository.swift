import FirebaseAuth
import FirebaseFirestore
import Foundation
import OurDaysCore

/// Reads the signed-in user's profile and active couple (spec §12). Writes to membership happen only in functions.
final class FirestoreCoupleRepository: CoupleRepository, @unchecked Sendable {
    private let db: Firestore

    init(db: Firestore = .firestore()) {
        self.db = db
    }

    private func uid() throws -> String {
        guard let uid = Auth.auth().currentUser?.uid else { throw PairingFailure(.unauthenticated) }
        return uid
    }

    func currentUser() async throws -> UserProfile {
        let uid = try uid()
        let snapshot = try await db.collection("users").document(uid).getDocument()
        let name = snapshot.data()?["displayName"] as? String ?? Auth.auth().currentUser?.displayName ?? ""
        return UserProfile(id: uid, displayName: name, nickname: nil)
    }

    func activeCouple() async throws -> Couple? {
        let uid = try uid()
        let user = try await db.collection("users").document(uid).getDocument()
        guard let coupleID = user.data()?["activeCoupleId"] as? String else { return nil }
        let snapshot = try await db.collection("couples").document(coupleID).getDocument()
        guard let data = snapshot.data(),
              let members = data["memberIds"] as? [String],
              let start = (data["relationshipStartDate"] as? String).flatMap(LocalDate.init(isoString:)),
              let statusRaw = data["status"] as? String,
              let status = CoupleStatus(rawValue: statusRaw),
              status != .archived else { return nil }
        return Couple(
            id: coupleID,
            memberIDs: members,
            relationshipStartDate: start,
            timeZoneIdentifier: data["timezone"] as? String ?? TimeZone.current.identifier,
            name: data["name"] as? String ?? "",
            status: status
        )
    }

    func profiles(ids: [String]) async throws -> [UserProfile] {
        var result: [UserProfile] = []
        for id in ids {
            // Rules allow reading only self and the active partner.
            let snapshot = try await db.collection("users").document(id).getDocument()
            if let name = snapshot.data()?["displayName"] as? String {
                result.append(UserProfile(id: id, displayName: name, nickname: nil))
            }
        }
        return result
    }
}
