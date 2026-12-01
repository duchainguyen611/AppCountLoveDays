import FirebaseAuth
import FirebaseFirestore
import Foundation
import OurDaysCore

/// Shared content under couples/{coupleId}/… (spec §12). Field names and validation match
/// firebase/firestore.rules; author-only edits and memory versioning are enforced there too.
final class FirestoreContentRepository: MemoryRepository, EventRepository, GoalRepository, @unchecked Sendable {
    private let db: Firestore

    init(db: Firestore = .firestore()) {
        self.db = db
    }

    // MARK: Context

    private func uid() throws -> String {
        guard let uid = Auth.auth().currentUser?.uid else { throw PairingFailure(.unauthenticated) }
        return uid
    }

    /// Resolved on each call so pairing / unlinking is picked up immediately.
    private func coupleDocument() async throws -> DocumentReference {
        let user = try await db.collection("users").document(try uid()).getDocument()
        guard let id = user.data()?["activeCoupleId"] as? String else { throw DomainError.notPaired }
        return db.collection("couples").document(id)
    }

    private static func map(_ error: Error) -> Error {
        let ns = error as NSError
        if ns.domain == "OurDays" && ns.code == 409 { return DomainError.conflict }
        guard ns.domain == FirestoreErrorDomain, let code = FirestoreErrorCode.Code(rawValue: ns.code) else { return error }
        switch code {
        case .permissionDenied: return DomainError.permissionDenied
        case .unavailable, .deadlineExceeded: return DomainError.offline
        case .notFound: return DomainError.notFound
        default: return error
        }
    }

    private func run<T>(_ work: () async throws -> T) async throws -> T {
        do { return try await work() } catch { throw Self.map(error) }
    }

    // MARK: Memories

    func memories() async throws -> [Memory] {
        try await run {
            let snapshot = try await coupleDocument().collection("memories")
                .order(by: "occurredOn", descending: true).limit(to: 200).getDocuments()
            return snapshot.documents.compactMap(Self.memory)
        }
    }

    func createMemory(_ draft: MemoryDraft) async throws -> Memory {
        try await run {
            let ref = try await coupleDocument().collection("memories").document()
            var data = Self.memoryFields(draft)
            data["authorId"] = try uid()
            data["version"] = 1
            data["createdAt"] = FieldValue.serverTimestamp()
            data["updatedAt"] = FieldValue.serverTimestamp()
            try await ref.setData(data)
            return Memory(id: ref.documentID, authorID: try uid(), title: data["title"] as! String, body: draft.body,
                          occurredOn: draft.occurredOn, mood: draft.mood, locationText: data["locationText"] as? String,
                          mediaCount: draft.mediaIDs.count, type: draft.type, mediaIDs: draft.mediaIDs, version: 1)
        }
    }

    func updateMemory(_ memory: Memory, with draft: MemoryDraft) async throws -> Memory {
        try await run {
            let ref = try await coupleDocument().collection("memories").document(memory.id)
            // Transaction compares the version we loaded with the stored one (concurrent edits, spec §13).
            _ = try await db.runTransaction { tx, errorPointer in
                do {
                    let current = try tx.getDocument(ref)
                    guard (current.data()?["version"] as? Int) == memory.version else {
                        errorPointer?.pointee = NSError(domain: "OurDays", code: 409)
                        return nil
                    }
                    var data = Self.memoryFields(draft)
                    data["version"] = memory.version + 1
                    data["updatedAt"] = FieldValue.serverTimestamp()
                    if draft.mood == nil { data["mood"] = FieldValue.delete() }
                    if draft.locationText.isEmpty { data["locationText"] = FieldValue.delete() }
                    tx.updateData(data, forDocument: ref)
                    return nil
                } catch {
                    errorPointer?.pointee = error as NSError
                    return nil
                }
            }
            var updated = memory
            updated.title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
            updated.body = draft.body
            updated.occurredOn = draft.occurredOn
            updated.mood = draft.mood
            updated.locationText = draft.locationText.isEmpty ? nil : draft.locationText
            updated.mediaIDs = draft.mediaIDs
            updated.mediaCount = draft.mediaIDs.count
            updated.version += 1
            return updated
        }
    }

    func deleteMemory(id: String) async throws {
        try await run { try await coupleDocument().collection("memories").document(id).delete() }
    }

    private static func memoryFields(_ d: MemoryDraft) -> [String: Any] {
        var data: [String: Any] = [
            "title": d.title.trimmingCharacters(in: .whitespacesAndNewlines),
            "body": d.body,
            "occurredOn": d.occurredOn.isoString,
            "type": d.type.rawValue,
            "mediaIds": d.mediaIDs,
        ]
        if let mood = d.mood { data["mood"] = mood.rawValue }
        if !d.locationText.isEmpty { data["locationText"] = d.locationText }
        return data
    }

    private static func memory(_ doc: QueryDocumentSnapshot) -> Memory? {
        let d = doc.data()
        guard let author = d["authorId"] as? String, let title = d["title"] as? String,
              let date = (d["occurredOn"] as? String).flatMap(LocalDate.init(isoString:)) else { return nil }
        let media = d["mediaIds"] as? [String] ?? []
        return Memory(
            id: doc.documentID, authorID: author, title: title, body: d["body"] as? String ?? "",
            occurredOn: date, mood: (d["mood"] as? String).flatMap(Mood.init(rawValue:)),
            locationText: d["locationText"] as? String, mediaCount: media.count,
            type: (d["type"] as? String).flatMap(MemoryType.init(rawValue:)) ?? .memory,
            mediaIDs: media, version: d["version"] as? Int ?? 1
        )
    }

    // MARK: Events

    func events() async throws -> [CoupleEvent] {
        try await run {
            let snapshot = try await coupleDocument().collection("events").limit(to: 300).getDocuments()
            return snapshot.documents.compactMap { doc in
                let d = doc.data()
                guard let author = d["authorId"] as? String, let title = d["title"] as? String,
                      let date = (d["date"] as? String).flatMap(LocalDate.init(isoString:)) else { return nil }
                return CoupleEvent(
                    id: doc.documentID, authorID: author, title: title,
                    kind: (d["kind"] as? String).flatMap(EventKind.init(rawValue:)) ?? .custom,
                    date: date,
                    recurrence: (d["recurrence"] as? String).flatMap(Recurrence.init(rawValue:)) ?? .none,
                    reminder: (d["reminderDaysBefore"] as? Int).flatMap(ReminderOffset.init(rawValue:)),
                    notes: d["notes"] as? String ?? ""
                )
            }
        }
    }

    func createEvent(_ draft: EventDraft) async throws -> CoupleEvent {
        try await run {
            let ref = try await coupleDocument().collection("events").document()
            let author = try uid()
            var data: [String: Any] = [
                "authorId": author,
                "title": draft.title.trimmingCharacters(in: .whitespacesAndNewlines),
                "kind": draft.kind.rawValue,
                "date": draft.date.isoString,
                "recurrence": draft.recurrence.rawValue,
                "notes": draft.notes,
                "createdAt": FieldValue.serverTimestamp(),
                "updatedAt": FieldValue.serverTimestamp(),
            ]
            data["reminderDaysBefore"] = draft.reminder?.rawValue ?? NSNull()
            try await ref.setData(data)
            return CoupleEvent(id: ref.documentID, authorID: author, title: data["title"] as! String, kind: draft.kind,
                               date: draft.date, recurrence: draft.recurrence, reminder: draft.reminder, notes: draft.notes)
        }
    }

    func deleteEvent(id: String) async throws {
        try await run { try await coupleDocument().collection("events").document(id).delete() }
    }

    // MARK: Goals

    func goals() async throws -> [Goal] {
        try await run {
            let snapshot = try await coupleDocument().collection("goals").limit(to: 300).getDocuments()
            return snapshot.documents.compactMap(Self.goal)
        }
    }

    @discardableResult
    func setDone(goalID: String, isDone: Bool) async throws -> Goal {
        try await run {
            let ref = try await coupleDocument().collection("goals").document(goalID)
            try await ref.updateData([
                "isDone": isDone,
                "completedBy": isDone ? try uid() : NSNull(),
                "completedAt": isDone ? FieldValue.serverTimestamp() : NSNull(),
                "updatedAt": FieldValue.serverTimestamp(),
            ])
            let snapshot = try await ref.getDocument()
            guard let data = snapshot.data(), let goal = Self.goal(id: snapshot.documentID, data) else { throw DomainError.notFound }
            return goal
        }
    }

    func createGoal(_ draft: GoalDraft) async throws -> Goal {
        try await run {
            let ref = try await coupleDocument().collection("goals").document()
            let author = try uid()
            var data: [String: Any] = [
                "authorId": author,
                "title": draft.title.trimmingCharacters(in: .whitespacesAndNewlines),
                "note": draft.note,
                "category": draft.category.rawValue,
                "isDone": false,
                "createdAt": FieldValue.serverTimestamp(),
                "updatedAt": FieldValue.serverTimestamp(),
            ]
            data["dueDate"] = draft.dueDate?.isoString ?? NSNull()
            try await ref.setData(data)
            return Goal(id: ref.documentID, authorID: author, title: data["title"] as! String, note: draft.note,
                        category: draft.category, dueDate: draft.dueDate, isDone: false, completedAt: nil)
        }
    }

    func deleteGoal(id: String) async throws {
        try await run { try await coupleDocument().collection("goals").document(id).delete() }
    }

    private static func goal(_ doc: QueryDocumentSnapshot) -> Goal? {
        goal(id: doc.documentID, doc.data())
    }

    private static func goal(id: String, _ d: [String: Any]) -> Goal? {
        guard let author = d["authorId"] as? String, let title = d["title"] as? String else { return nil }
        return Goal(
            id: id, authorID: author, title: title, note: d["note"] as? String ?? "",
            category: (d["category"] as? String).flatMap(GoalCategory.init(rawValue:)) ?? .experience,
            dueDate: (d["dueDate"] as? String).flatMap(LocalDate.init(isoString:)),
            isDone: d["isDone"] as? Bool ?? false,
            completedAt: (d["completedAt"] as? Timestamp)?.dateValue()
        )
    }
}
