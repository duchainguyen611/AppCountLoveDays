import Foundation
import OurDaysCore

// Domain entities mirror the proposed Firestore model (spec §12) without Firebase types.

struct UserProfile: Identifiable, Hashable, Sendable {
    let id: String
    var displayName: String
    var nickname: String?
}

enum CoupleStatus: String, Sendable {
    case solo, active, archived
}

struct Couple: Identifiable, Hashable, Sendable {
    let id: String
    var memberIDs: [String]
    /// Shared data (spec §11.2): one start date for both members.
    var relationshipStartDate: LocalDate
    /// IANA identifier of the couple's shared timezone, e.g. "Asia/Ho_Chi_Minh".
    var timeZoneIdentifier: String
    var name: String
    var status: CoupleStatus

    var timeZone: TimeZone { TimeZone(identifier: timeZoneIdentifier) ?? .current }
    var isPaired: Bool { status == .active && memberIDs.count == 2 }
}

enum Mood: String, CaseIterable, Sendable {
    case love, happy, calm, excited, nostalgic

    var emoji: String {
        switch self {
        case .love: "🥰"
        case .happy: "😊"
        case .calm: "😌"
        case .excited: "🤩"
        case .nostalgic: "🥹"
        }
    }
}

enum MemoryType: String, Sendable {
    case memory, journal
}

struct Memory: Identifiable, Hashable, Sendable {
    let id: String
    var authorID: String
    var title: String
    var body: String
    var occurredOn: LocalDate
    var mood: Mood?
    var locationText: String?
    var mediaCount: Int
    var type: MemoryType
    var mediaIDs: [String] = []
    /// Optimistic concurrency: bumped by one on each update (enforced by Rules).
    var version: Int = 1
}

/// Fields the user edits; ids, author and timestamps are set by the repository.
struct MemoryDraft: Equatable, Sendable {
    var title = ""
    var body = ""
    var occurredOn: LocalDate
    var mood: Mood?
    var locationText = ""
    var type: MemoryType = .memory
    var mediaIDs: [String] = []

    var isValid: Bool {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return !t.isEmpty && t.count <= 120 && body.count <= 10_000 && locationText.count <= 120
    }
}

struct EventDraft: Equatable, Sendable {
    var title = ""
    var kind: EventKind = .date
    var date: LocalDate
    var recurrence: Recurrence = .none
    var reminder: ReminderOffset? = .oneDayBefore
    var notes = ""

    var isValid: Bool {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return !t.isEmpty && t.count <= 120 && notes.count <= 2000
    }
}

struct GoalDraft: Equatable, Sendable {
    var title = ""
    var note = ""
    var category: GoalCategory = .experience
    var dueDate: LocalDate?

    var isValid: Bool {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return !t.isEmpty && t.count <= 120 && note.count <= 1000
    }
}

enum EventKind: String, CaseIterable, Sendable {
    case birthday, anniversary, date, custom

    var systemImage: String {
        switch self {
        case .birthday: "gift.fill"
        case .anniversary: "heart.circle.fill"
        case .date: "cup.and.saucer.fill"
        case .custom: "star.fill"
        }
    }
}

struct CoupleEvent: Identifiable, Hashable, Sendable {
    let id: String
    var authorID: String
    var title: String
    var kind: EventKind
    var date: LocalDate
    var recurrence: Recurrence
    var reminder: ReminderOffset?
    var notes: String
}

enum GoalCategory: String, CaseIterable, Sendable {
    case travel, food, experience, entertainment, future

    var systemImage: String {
        switch self {
        case .travel: "airplane"
        case .food: "fork.knife"
        case .experience: "sparkles"
        case .entertainment: "film"
        case .future: "house.fill"
        }
    }
}

struct Goal: Identifiable, Hashable, Sendable {
    let id: String
    var authorID: String
    var title: String
    var note: String
    var category: GoalCategory
    var dueDate: LocalDate?
    var isDone: Bool
    var completedAt: Date?
}

/// User-initiated interactions only (spec §5.8). There is intentionally no online/seen/activity state.
enum InteractionType: String, CaseIterable, Sendable {
    case loveYou, hug, missYou, kiss, goodMorning, goodNight

    var systemImage: String {
        switch self {
        case .loveYou: "heart.fill"
        case .hug: "figure.2.arms.open"
        case .missYou: "cloud.heavyrain.fill"
        case .kiss: "mouth.fill"
        case .goodMorning: "sun.max.fill"
        case .goodNight: "moon.stars.fill"
        }
    }

    /// Quick actions shown on Home (spec §5.3: Tim, Ôm, Nhớ, Chúc).
    static let quickActions: [InteractionType] = [.loveYou, .hug, .missYou, .goodMorning]
}

struct Interaction: Identifiable, Hashable, Sendable {
    let id: String
    var senderID: String
    var recipientID: String
    var type: InteractionType
    var createdAt: Date
}
