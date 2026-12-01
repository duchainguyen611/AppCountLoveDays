import FirebaseAuth
import FirebaseFirestore
import FirebaseFunctions
import Foundation
import OurDaysCore

final class FirebaseV2Repository: V2Repository, @unchecked Sendable {
    private let functions: Functions
    private let db: Firestore

    init(functions: Functions = FirebaseBootstrap.functions(), db: Firestore = .firestore()) {
        self.functions = functions
        self.db = db
    }

    private func call(_ name: String, _ data: [String: Any] = [:]) async throws -> [String: Any] {
        do {
            return (try await functions.httpsCallable(name).call(data)).data as? [String: Any] ?? [:]
        } catch let error as NSError where error.domain == FunctionsErrorDomain {
            let reason = (error.userInfo[FunctionsErrorDetailsKey] as? [String: Any])?["reason"] as? String
            switch reason {
            case "not-paired": throw DomainError.notPaired
            case "letter-locked", "not-requester", "not-issuer": throw DomainError.permissionDenied
            default: throw error
            }
        }
    }

    func letters() async throws -> [LoveLetter] {
        guard let uid = Auth.auth().currentUser?.uid else { return [] }
        let user = try await db.collection("users").document(uid).getDocument()
        guard let coupleID = user.data()?["activeCoupleId"] as? String else { return [] }
        let base = db.collection("couples").document(coupleID).collection("loveLetters")
        // Two queries that match the read rule (author or recipient).
        async let mine = base.whereField("authorId", isEqualTo: uid).getDocuments()
        async let toMe = base.whereField("recipientId", isEqualTo: uid).getDocuments()
        let docs = try await mine.documents + toMe.documents
        return docs.compactMap { doc in
            let d = doc.data()
            guard d["withdrawn"] as? Bool != true else { return nil }
            let opened = (d["status"] as? String) == "opened"
            return LoveLetter(
                id: doc.documentID,
                isMine: (d["authorId"] as? String) == uid,
                openMode: (d["openMode"] as? String) == "date" ? .date : .random,
                openOn: (d["openOn"] as? String).flatMap(LocalDate.init(isoString:)),
                isOpened: opened,
                body: opened ? d["body"] as? String : nil
            )
        }
    }

    func writeLetter(body: String, openOn: LocalDate?) async throws {
        var data: [String: Any] = ["body": body, "openMode": openOn == nil ? "random" : "date"]
        if let openOn { data["openOn"] = openOn.isoString }
        _ = try await call("writeLetter", data)
    }

    func openLetter(id: String) async throws -> String {
        try await call("openLetter", ["letterId": id])["body"] as? String ?? ""
    }

    func openRandomLetter() async throws -> String? {
        (try await call("openRandomLetter")["letter"] as? [String: Any])?["body"] as? String
    }

    func todayQuestion() async throws -> DailyQuestion {
        let d = try await call("todayQuestion")
        let uid = Auth.auth().currentUser?.uid ?? ""
        let answers = d["answers"] as? [String: String]
        return DailyQuestion(
            dateKey: d["dateKey"] as? String ?? "",
            text: d["text"] as? String ?? "",
            answeredByMe: d["answeredByMe"] as? Bool ?? false,
            answeredByPartner: d["answeredByPartner"] as? Bool ?? false,
            revealed: d["revealed"] as? Bool ?? false,
            myAnswer: answers?[uid],
            partnerAnswer: answers?.first { $0.key != uid }?.value
        )
    }

    func submitAnswer(dateKey: String, text: String) async throws {
        _ = try await call("submitAnswer", ["dateKey": dateKey, "text": text])
    }

    func checkIn() async throws -> StreakInfo { Self.streak(try await call("checkIn")) }
    func streak() async throws -> StreakInfo { Self.streak(try await call("getStreak")) }

    private static func streak(_ d: [String: Any]) -> StreakInfo {
        let week = (d["week"] as? [[String: Any]] ?? []).map {
            StreakDay(date: $0["date"] as? String ?? "", me: $0["me"] as? Bool ?? false, partner: $0["partner"] as? Bool ?? false)
        }
        return StreakInfo(current: d["current"] as? Int ?? 0, longest: d["longest"] as? Int ?? 0, week: week)
    }
}
