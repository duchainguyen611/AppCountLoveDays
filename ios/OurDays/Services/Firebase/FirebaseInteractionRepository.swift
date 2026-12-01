import FirebaseAuth
import FirebaseFirestore
import FirebaseFunctions
import Foundation

/// Interactions go through the sendInteraction function (server derives sender/recipient, dedupes
/// by clientRequestId, rate limits, pushes). The inbox is read directly (Rules: sender/recipient only).
final class FirebaseInteractionRepository: InteractionRepository, @unchecked Sendable {
    private let functions: Functions
    private let db: Firestore

    init(functions: Functions = FirebaseBootstrap.functions(), db: Firestore = .firestore()) {
        self.functions = functions
        self.db = db
    }

    func send(_ type: InteractionType, clientRequestID: UUID) async throws {
        do {
            _ = try await functions.httpsCallable("sendInteraction").call([
                "type": type.rawValue,
                "clientRequestId": clientRequestID.uuidString,
            ])
        } catch let error as NSError where error.domain == FunctionsErrorDomain {
            let reason = (error.userInfo[FunctionsErrorDetailsKey] as? [String: Any])?["reason"] as? String
            switch (FunctionsErrorCode(rawValue: error.code), reason) {
            case (_, "not-paired"): throw DomainError.notPaired
            case (_, "rate-limited"): throw DomainError.rateLimited
            case (.unavailable?, _), (.deadlineExceeded?, _): throw DomainError.offline
            default: throw error
            }
        } catch let error as NSError where error.domain == NSURLErrorDomain {
            throw DomainError.offline
        }
    }

    func inbox() async throws -> [Interaction] {
        guard let uid = Auth.auth().currentUser?.uid else { return [] }
        let user = try await db.collection("users").document(uid).getDocument()
        guard let coupleID = user.data()?["activeCoupleId"] as? String else { return [] }
        let snapshot = try await db.collection("couples").document(coupleID).collection("interactions")
            .whereField("recipientId", isEqualTo: uid)
            .order(by: "createdAt", descending: true)
            .limit(to: 50)
            .getDocuments()
        return snapshot.documents.compactMap { doc in
            let d = doc.data()
            guard let sender = d["senderId"] as? String, let recipient = d["recipientId"] as? String,
                  let type = (d["type"] as? String).flatMap(InteractionType.init(rawValue:)) else { return nil }
            return Interaction(id: doc.documentID, senderID: sender, recipientID: recipient, type: type,
                               createdAt: (d["createdAt"] as? Timestamp)?.dateValue() ?? Date())
        }
    }
}
