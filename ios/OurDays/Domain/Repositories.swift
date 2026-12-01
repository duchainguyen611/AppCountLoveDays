import Foundation

// Repository protocols — Features depend on these, never on Firebase directly (spec §10).
// Phase 1 ships in-memory implementations; Firebase implementations arrive in Phase 2–3.

protocol CoupleRepository: Sendable {
    func currentUser() async throws -> UserProfile
    /// `nil` when the user has not created a couple space yet.
    func activeCouple() async throws -> Couple?
    func profiles(ids: [String]) async throws -> [UserProfile]
}

protocol MemoryRepository: Sendable {
    /// Newest first.
    func memories() async throws -> [Memory]
    func createMemory(_ draft: MemoryDraft) async throws -> Memory
    /// Author only; fails with `.conflict` if someone saved a newer version meanwhile.
    func updateMemory(_ memory: Memory, with draft: MemoryDraft) async throws -> Memory
    func deleteMemory(id: String) async throws
}

protocol EventRepository: Sendable {
    func events() async throws -> [CoupleEvent]
    func createEvent(_ draft: EventDraft) async throws -> CoupleEvent
    func deleteEvent(id: String) async throws
}

protocol GoalRepository: Sendable {
    func goals() async throws -> [Goal]
    @discardableResult
    func setDone(goalID: String, isDone: Bool) async throws -> Goal
    func createGoal(_ draft: GoalDraft) async throws -> Goal
    func deleteGoal(id: String) async throws
}

extension Notification.Name {
    /// Posted after shared content changes so open screens reload.
    static let ourDaysContentChanged = Notification.Name("ourDays.contentChanged")
}

protocol InteractionRepository: Sendable {
    /// `clientRequestID` makes retries idempotent on the backend (spec §13).
    func send(_ type: InteractionType, clientRequestID: UUID) async throws
    func inbox() async throws -> [Interaction]
}

enum DomainError: Error, Equatable, Sendable {
    case notPaired
    case notFound
    case offline
    case rateLimited
    /// The item was changed by the partner since it was loaded.
    case conflict
    case permissionDenied
}

protocol AppClock: Sendable {
    var now: Date { get }
}

struct SystemClock: AppClock {
    var now: Date { Date() }
}

struct FixedClock: AppClock {
    let now: Date
}
