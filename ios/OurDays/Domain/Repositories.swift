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
    /// Newest first. Pagination / realtime listeners are added in Phase 3.
    func memories() async throws -> [Memory]
}

protocol EventRepository: Sendable {
    func events() async throws -> [CoupleEvent]
}

protocol GoalRepository: Sendable {
    func goals() async throws -> [Goal]
    @discardableResult
    func setDone(goalID: String, isDone: Bool) async throws -> Goal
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
