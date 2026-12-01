import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage
import Foundation

/// Storage paths couples/{coupleId}/media/{mediaId}/{original|thumbnail}; access is checked by
/// storage.rules against current membership. No public download URLs are created (spec §12).
final class FirebaseMediaRepository: MediaRepository, @unchecked Sendable {
    private let db: Firestore
    private let storage: Storage
    private static let maxDownload: Int64 = 30 * 1024 * 1024

    init(db: Firestore = .firestore(), storage: Storage = .storage()) {
        self.db = db
        self.storage = storage
    }

    private func context() async throws -> (uid: String, coupleID: String) {
        guard let uid = Auth.auth().currentUser?.uid else { throw PairingFailure(.unauthenticated) }
        let user = try await db.collection("users").document(uid).getDocument()
        guard let coupleID = user.data()?["activeCoupleId"] as? String else { throw DomainError.notPaired }
        return (uid, coupleID)
    }

    func uploadImage(original: Data, thumbnail: Data, progress: @escaping @Sendable (Double) -> Void) async throws -> String {
        let (uid, coupleID) = try await context()
        let doc = db.collection("couples").document(coupleID).collection("media").document()
        let base = "couples/\(coupleID)/media/\(doc.documentID)"

        // Pending metadata first, so an interrupted upload is visible and can be cleaned up (spec §5.5).
        try await doc.setData([
            "uploaderId": uid,
            "storagePath": "\(base)/original",
            "mimeType": "image/jpeg",
            "sizeBytes": original.count,
            "status": "pending",
            "createdAt": FieldValue.serverTimestamp(),
        ])

        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"
        metadata.customMetadata = ["uploaderId": uid]

        do {
            _ = try await storage.reference(withPath: "\(base)/thumbnail").putDataAsync(thumbnail, metadata: metadata)
            progress(0.1)
            _ = try await storage.reference(withPath: "\(base)/original").putDataAsync(original, metadata: metadata) { p in
                guard let p, p.totalUnitCount > 0 else { return }
                progress(0.1 + 0.9 * Double(p.completedUnitCount) / Double(p.totalUnitCount))
            }
            try await doc.updateData(["status": "ready", "thumbnailPath": "\(base)/thumbnail"])
            return doc.documentID
        } catch {
            try? await doc.updateData(["status": "failed"])
            throw error
        }
    }

    func thumbnail(mediaID: String) async throws -> Data {
        let (_, coupleID) = try await context()
        return try await storage.reference(withPath: "couples/\(coupleID)/media/\(mediaID)/thumbnail").data(maxSize: Self.maxDownload)
    }

    func original(mediaID: String) async throws -> Data {
        let (_, coupleID) = try await context()
        return try await storage.reference(withPath: "couples/\(coupleID)/media/\(mediaID)/original").data(maxSize: Self.maxDownload)
    }
}
