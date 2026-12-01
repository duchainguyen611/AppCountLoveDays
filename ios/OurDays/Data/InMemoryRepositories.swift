import Foundation

// In-memory repositories used in Phase 1 (no backend yet), for SwiftUI previews and unit tests.
// They are replaced by Firebase-backed implementations in Phase 2–3 via AppContainer.

actor InMemoryCoupleRepository: CoupleRepository {
    private let user: UserProfile
    private let couple: Couple?
    private let profiles: [UserProfile]

    init(user: UserProfile, couple: Couple?, profiles: [UserProfile]) {
        self.user = user
        self.couple = couple
        self.profiles = profiles
    }

    func currentUser() async throws -> UserProfile { user }
    func activeCouple() async throws -> Couple? { couple }
    func profiles(ids: [String]) async throws -> [UserProfile] {
        profiles.filter { ids.contains($0.id) }
    }
}

actor InMemoryMemoryRepository: MemoryRepository {
    private var items: [Memory]
    init(items: [Memory] = []) { self.items = items }

    func memories() async throws -> [Memory] {
        items.sorted { $0.occurredOn > $1.occurredOn }
    }
}

actor InMemoryEventRepository: EventRepository {
    private var items: [CoupleEvent]
    init(items: [CoupleEvent] = []) { self.items = items }

    func events() async throws -> [CoupleEvent] { items }
}

actor InMemoryGoalRepository: GoalRepository {
    private var items: [Goal]
    private let clock: AppClock

    init(items: [Goal] = [], clock: AppClock = SystemClock()) {
        self.items = items
        self.clock = clock
    }

    func goals() async throws -> [Goal] { items }

    @discardableResult
    func setDone(goalID: String, isDone: Bool) async throws -> Goal {
        guard let index = items.firstIndex(where: { $0.id == goalID }) else { throw DomainError.notFound }
        items[index].isDone = isDone
        items[index].completedAt = isDone ? clock.now : nil
        return items[index]
    }
}

actor InMemoryInteractionRepository: InteractionRepository {
    private var received: [Interaction]
    private var sentRequestIDs: Set<UUID> = []
    private let isPaired: Bool
    private let latency: Duration
    /// Test hook: makes the next `send` fail.
    private var failNext = false

    init(received: [Interaction] = [], isPaired: Bool, latency: Duration = .milliseconds(400)) {
        self.received = received
        self.isPaired = isPaired
        self.latency = latency
    }

    func failNextSend() { failNext = true }

    func send(_ type: InteractionType, clientRequestID: UUID) async throws {
        guard isPaired else { throw DomainError.notPaired }
        try await Task.sleep(for: latency)
        if failNext {
            failNext = false
            throw DomainError.offline
        }
        // Idempotent: a retried request ID is accepted once.
        sentRequestIDs.insert(clientRequestID)
    }

    var sentCount: Int { sentRequestIDs.count }

    func inbox() async throws -> [Interaction] {
        received.sorted { $0.createdAt > $1.createdAt }
    }
}
