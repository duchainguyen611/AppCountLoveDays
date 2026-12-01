import Foundation
import OurDaysCore

// V2 emotional features (spec §7). Secrets are enforced by Cloud Functions; the client only
// sees what the server already decided to reveal.

struct LoveLetter: Identifiable, Equatable, Sendable {
    enum OpenMode: String, Sendable { case random, date }
    let id: String
    let isMine: Bool
    let openMode: OpenMode
    let openOn: LocalDate?
    let isOpened: Bool
    /// Present only after opening.
    let body: String?
}

struct DailyQuestion: Equatable, Sendable {
    let dateKey: String
    let text: String
    let answeredByMe: Bool
    let answeredByPartner: Bool
    let revealed: Bool
    let myAnswer: String?
    let partnerAnswer: String?
}

struct StreakDay: Equatable, Sendable {
    let date: String
    let me: Bool
    let partner: Bool
}

struct StreakInfo: Equatable, Sendable {
    let current: Int
    let longest: Int
    let week: [StreakDay]
}

protocol V2Repository: Sendable {
    func letters() async throws -> [LoveLetter]
    func writeLetter(body: String, openOn: LocalDate?) async throws
    func openLetter(id: String) async throws -> String
    func openRandomLetter() async throws -> String?
    func todayQuestion() async throws -> DailyQuestion
    func submitAnswer(dateKey: String, text: String) async throws
    func checkIn() async throws -> StreakInfo
    func streak() async throws -> StreakInfo
}

/// Local simulation for Debug/previews: same visibility rules as the server.
actor InMemoryV2Repository: V2Repository {
    private var store: [(id: String, mine: Bool, openOn: LocalDate?, opened: Bool, body: String)] = [
        ("l1", false, nil, false, "Cảm ơn vì đã luôn ở đây ♡"),
    ]
    private var myAnswer: String?
    private var checkedToday = false
    private let today: LocalDate

    init(today: LocalDate = LocalDate(Date(), in: .current)) { self.today = today }

    func letters() async throws -> [LoveLetter] {
        store.map { LoveLetter(id: $0.id, isMine: $0.mine, openMode: $0.openOn == nil ? .random : .date, openOn: $0.openOn, isOpened: $0.opened, body: $0.opened ? $0.body : nil) }
    }

    func writeLetter(body: String, openOn: LocalDate?) async throws {
        store.append((UUID().uuidString, true, openOn, false, body))
    }

    func openLetter(id: String) async throws -> String {
        guard let i = store.firstIndex(where: { $0.id == id }), !store[i].mine else { throw DomainError.permissionDenied }
        if let date = store[i].openOn, date > today { throw DomainError.permissionDenied }
        store[i].opened = true
        return store[i].body
    }

    func openRandomLetter() async throws -> String? {
        guard let letter = store.first(where: { !$0.mine && !$0.opened && $0.openOn == nil }) else { return nil }
        return try await openLetter(id: letter.id)
    }

    func todayQuestion() async throws -> DailyQuestion {
        DailyQuestion(dateKey: today.isoString, text: "Kỷ niệm nào bạn muốn sống lại một lần nữa?", answeredByMe: myAnswer != nil,
                      answeredByPartner: true, revealed: myAnswer != nil, myAnswer: myAnswer, partnerAnswer: myAnswer == nil ? nil : "Buổi hẹn đầu tiên ở Hồ Tây")
    }

    func submitAnswer(dateKey: String, text: String) async throws { myAnswer = text }

    func checkIn() async throws -> StreakInfo {
        checkedToday = true
        return try await streak()
    }

    func streak() async throws -> StreakInfo {
        let week = (0..<7).map { i in
            let date = today.adding(days: i - 6)
            return StreakDay(date: date.isoString, me: i < 6 || checkedToday, partner: i < 6)
        }
        return StreakInfo(current: 6, longest: 12, week: week)
    }
}
