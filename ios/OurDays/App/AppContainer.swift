import Foundation

/// Composition root: constructor injection of repository protocols (spec §10).
@MainActor
final class AppContainer {
    let coupleRepository: CoupleRepository
    let memoryRepository: MemoryRepository
    let eventRepository: EventRepository
    let goalRepository: GoalRepository
    let interactionRepository: InteractionRepository
    let clock: AppClock

    init(
        coupleRepository: CoupleRepository,
        memoryRepository: MemoryRepository,
        eventRepository: EventRepository,
        goalRepository: GoalRepository,
        interactionRepository: InteractionRepository,
        clock: AppClock = SystemClock()
    ) {
        self.coupleRepository = coupleRepository
        self.memoryRepository = memoryRepository
        self.eventRepository = eventRepository
        self.goalRepository = goalRepository
        self.interactionRepository = interactionRepository
        self.clock = clock
    }

    /// Phase 1: no backend. Debug uses sample data; Release starts empty.
    /// Phase 2 replaces this with Firebase-backed repositories.
    static func makeDefault() -> AppContainer {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uiTestingSolo") {
            return sample(couple: SampleData.soloCouple)
        }
        return sample(couple: SampleData.couple)
        #else
        let placeholder = UserProfile(id: "local", displayName: "", nickname: nil)
        return AppContainer(
            coupleRepository: InMemoryCoupleRepository(user: placeholder, couple: nil, profiles: [placeholder]),
            memoryRepository: InMemoryMemoryRepository(),
            eventRepository: InMemoryEventRepository(),
            goalRepository: InMemoryGoalRepository(),
            interactionRepository: InMemoryInteractionRepository(isPaired: false)
        )
        #endif
    }

    #if DEBUG
    static func sample(couple: Couple = SampleData.couple, clock: AppClock = SystemClock()) -> AppContainer {
        AppContainer(
            coupleRepository: InMemoryCoupleRepository(user: SampleData.me, couple: couple, profiles: [SampleData.me, SampleData.partner]),
            memoryRepository: InMemoryMemoryRepository(items: SampleData.memories),
            eventRepository: InMemoryEventRepository(items: SampleData.events),
            goalRepository: InMemoryGoalRepository(items: SampleData.goals, clock: clock),
            interactionRepository: InMemoryInteractionRepository(received: SampleData.inbox, isPaired: couple.isPaired),
            clock: clock
        )
    }

    /// Previews pin "today" to the spec example date (2026-12-01, Asia/Ho_Chi_Minh).
    static let preview = sample(clock: FixedClock(now: Date(timeIntervalSince1970: 1_796_101_200)))
    #endif
}
