import Foundation

/// Composition root: constructor injection of repository protocols (spec §10).
@MainActor
final class AppContainer {
    let authService: AuthService
    let pairingRepository: PairingRepository
    let coupleRepository: CoupleRepository
    let memoryRepository: MemoryRepository
    let eventRepository: EventRepository
    let goalRepository: GoalRepository
    let interactionRepository: InteractionRepository
    let mediaRepository: MediaRepository
    let v2Repository: V2Repository
    let clock: AppClock
    /// True when backed by Firebase; false for in-memory (Debug/previews/tests or missing config).
    let isLive: Bool

    init(
        authService: AuthService,
        pairingRepository: PairingRepository,
        coupleRepository: CoupleRepository,
        memoryRepository: MemoryRepository,
        eventRepository: EventRepository,
        goalRepository: GoalRepository,
        interactionRepository: InteractionRepository,
        mediaRepository: MediaRepository = InMemoryMediaRepository(),
        v2Repository: V2Repository = InMemoryV2Repository(),
        clock: AppClock = SystemClock(),
        isLive: Bool = false
    ) {
        self.authService = authService
        self.pairingRepository = pairingRepository
        self.coupleRepository = coupleRepository
        self.memoryRepository = memoryRepository
        self.eventRepository = eventRepository
        self.goalRepository = goalRepository
        self.interactionRepository = interactionRepository
        self.mediaRepository = mediaRepository
        self.v2Repository = v2Repository
        self.clock = clock
        self.isLive = isLive
    }

    /// Firebase when `GoogleService-Info.plist` is present; otherwise in-memory.
    static func makeDefault() -> AppContainer {
        if FirebaseBootstrap.configureIfAvailable() {
            return live()
        }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uiTestingSolo") {
            return sample(couple: SampleData.soloCouple)
        }
        return sample(couple: SampleData.couple)
        #else
        let placeholder = UserProfile(id: "local", displayName: "", nickname: nil)
        return AppContainer(
            authService: InMemoryAuthService(),
            pairingRepository: InMemoryPairingRepository(),
            coupleRepository: InMemoryCoupleRepository(user: placeholder, couple: nil, profiles: [placeholder]),
            memoryRepository: InMemoryMemoryRepository(),
            eventRepository: InMemoryEventRepository(),
            goalRepository: InMemoryGoalRepository(),
            interactionRepository: InMemoryInteractionRepository(isPaired: false)
        )
        #endif
    }

    /// Phase 2: auth, pairing and couple come from Firebase. Memories, events, goals and
    /// interactions stay in-memory (empty) until Phase 3–4.
    private static func live() -> AppContainer {
        let content = FirestoreContentRepository()
        return AppContainer(
            authService: FirebaseAuthService(),
            pairingRepository: FirebasePairingRepository(),
            coupleRepository: FirestoreCoupleRepository(),
            memoryRepository: content,
            eventRepository: content,
            goalRepository: content,
            interactionRepository: FirebaseInteractionRepository(),
            mediaRepository: FirebaseMediaRepository(),
            v2Repository: FirebaseV2Repository(),
            isLive: true
        )
    }

    #if DEBUG
    static func sample(couple: Couple? = SampleData.couple, clock: AppClock = SystemClock()) -> AppContainer {
        AppContainer(
            authService: InMemoryAuthService(user: AuthUser(uid: SampleData.me.id, displayName: SampleData.me.displayName)),
            pairingRepository: InMemoryPairingRepository(clock: clock),
            coupleRepository: InMemoryCoupleRepository(user: SampleData.me, couple: couple, profiles: [SampleData.me, SampleData.partner]),
            memoryRepository: InMemoryMemoryRepository(items: SampleData.memories, authorID: SampleData.me.id),
            eventRepository: InMemoryEventRepository(items: SampleData.events, authorID: SampleData.me.id),
            goalRepository: InMemoryGoalRepository(items: SampleData.goals, clock: clock),
            interactionRepository: InMemoryInteractionRepository(received: SampleData.inbox, isPaired: couple?.isPaired ?? false),
            clock: clock
        )
    }

    /// Previews pin "today" to the spec example date (2026-12-01, Asia/Ho_Chi_Minh).
    static let preview = sample(clock: FixedClock(now: Date(timeIntervalSince1970: 1_796_101_200)))
    #endif
}
