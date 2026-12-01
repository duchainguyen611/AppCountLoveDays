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
    private let authorID: String
    init(items: [Memory] = [], authorID: String = "local") {
        self.items = items
        self.authorID = authorID
    }

    func memories() async throws -> [Memory] {
        items.sorted { $0.occurredOn > $1.occurredOn }
    }

    func createMemory(_ draft: MemoryDraft) async throws -> Memory {
        let memory = Memory(
            id: UUID().uuidString, authorID: authorID, title: draft.title.trimmingCharacters(in: .whitespacesAndNewlines),
            body: draft.body, occurredOn: draft.occurredOn, mood: draft.mood,
            locationText: draft.locationText.isEmpty ? nil : draft.locationText,
            mediaCount: draft.mediaIDs.count, type: draft.type, mediaIDs: draft.mediaIDs, version: 1
        )
        items.append(memory)
        return memory
    }

    func updateMemory(_ memory: Memory, with draft: MemoryDraft) async throws -> Memory {
        guard let index = items.firstIndex(where: { $0.id == memory.id }) else { throw DomainError.notFound }
        guard items[index].authorID == authorID else { throw DomainError.permissionDenied }
        guard items[index].version == memory.version else { throw DomainError.conflict }
        var updated = items[index]
        updated.title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.body = draft.body
        updated.occurredOn = draft.occurredOn
        updated.mood = draft.mood
        updated.locationText = draft.locationText.isEmpty ? nil : draft.locationText
        updated.mediaIDs = draft.mediaIDs
        updated.mediaCount = draft.mediaIDs.count
        updated.version += 1
        items[index] = updated
        return updated
    }

    func deleteMemory(id: String) async throws {
        guard let index = items.firstIndex(where: { $0.id == id }) else { throw DomainError.notFound }
        guard items[index].authorID == authorID else { throw DomainError.permissionDenied }
        items.remove(at: index)
    }
}

actor InMemoryEventRepository: EventRepository {
    private var items: [CoupleEvent]
    private let authorID: String
    init(items: [CoupleEvent] = [], authorID: String = "local") {
        self.items = items
        self.authorID = authorID
    }

    func events() async throws -> [CoupleEvent] { items }

    func createEvent(_ draft: EventDraft) async throws -> CoupleEvent {
        let event = CoupleEvent(
            id: UUID().uuidString, authorID: authorID, title: draft.title.trimmingCharacters(in: .whitespacesAndNewlines),
            kind: draft.kind, date: draft.date, recurrence: draft.recurrence, reminder: draft.reminder, notes: draft.notes
        )
        items.append(event)
        return event
    }

    func deleteEvent(id: String) async throws {
        guard let index = items.firstIndex(where: { $0.id == id }) else { throw DomainError.notFound }
        guard items[index].authorID == authorID else { throw DomainError.permissionDenied }
        items.remove(at: index)
    }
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

    func createGoal(_ draft: GoalDraft) async throws -> Goal {
        let goal = Goal(
            id: UUID().uuidString, authorID: "local", title: draft.title.trimmingCharacters(in: .whitespacesAndNewlines),
            note: draft.note, category: draft.category, dueDate: draft.dueDate, isDone: false, completedAt: nil
        )
        items.append(goal)
        return goal
    }

    func deleteGoal(id: String) async throws {
        items.removeAll { $0.id == id }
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
