import SwiftUI
import Observation
import OurDaysCore

@MainActor
@Observable
final class HomeViewModel {
    struct UpcomingEvent: Equatable {
        let event: CoupleEvent
        let date: LocalDate
        let daysRemaining: Int
    }

    struct Content {
        let couple: Couple
        let me: UserProfile
        let partner: UserProfile?
        let elapsedDays: Int
        let breakdown: TogetherBreakdown
        let nextMilestone: UpcomingMilestone
        let nextEvent: UpcomingEvent?
        let recentMemories: [Memory]
        var specialOccasion: SpecialOccasion? = nil

        var isPaired: Bool { couple.isPaired && partner != nil }
    }

    enum State {
        case loading
        /// No couple space / start date yet → onboarding CTA.
        case notSetUp
        /// The shared start date is after today in the couple timezone.
        case startsInFuture(days: Int)
        case content(Content)
        case error(LocalizedStringKey)
    }

    private(set) var state: State = .loading

    private let coupleRepository: CoupleRepository
    private let memoryRepository: MemoryRepository
    private let eventRepository: EventRepository
    private let clock: AppClock
    /// Off in unit tests and previews so they never touch the shared App Group.
    private let syncsWidgets: Bool

    init(
        coupleRepository: CoupleRepository,
        memoryRepository: MemoryRepository,
        eventRepository: EventRepository,
        clock: AppClock,
        syncsWidgets: Bool = false
    ) {
        self.syncsWidgets = syncsWidgets
        self.coupleRepository = coupleRepository
        self.memoryRepository = memoryRepository
        self.eventRepository = eventRepository
        self.clock = clock
    }

    convenience init(container: AppContainer) {
        self.init(
            coupleRepository: container.coupleRepository,
            memoryRepository: container.memoryRepository,
            eventRepository: container.eventRepository,
            clock: container.clock,
            syncsWidgets: container.isLive
        )
    }

    func load() async {
        if case .content = state {} else { state = .loading }
        do {
            let me = try await coupleRepository.currentUser()
            guard let couple = try await coupleRepository.activeCouple() else {
                state = .notSetUp
                return
            }
            var partner: UserProfile?
            if let partnerID = couple.memberIDs.first(where: { $0 != me.id }) {
                partner = try await coupleRepository.profiles(ids: [partnerID]).first
            }

            let counter = LoveCounter(startDate: couple.relationshipStartDate, timeZone: couple.timeZone)
            let today = counter.today(at: clock.now)
            let elapsed: Int
            do {
                elapsed = try counter.elapsedDays(on: today)
            } catch LoveCounterError.startDateInFuture(let days) {
                state = .startsInFuture(days: days)
                return
            }

            async let memories = memoryRepository.memories()
            async let events = eventRepository.events()
            let allEvents = try await events

            state = .content(Content(
                couple: couple,
                me: me,
                partner: partner,
                elapsedDays: elapsed,
                breakdown: try counter.breakdown(on: today),
                nextMilestone: MilestoneCalculator(startDate: couple.relationshipStartDate).nextDayMilestone(onOrAfter: today),
                nextEvent: Self.nextEvent(in: allEvents, today: today),
                recentMemories: Array(try await memories.prefix(3)),
                specialOccasion: SpecialOccasionDetector.occasion(
                    on: today,
                    startDate: couple.relationshipStartDate,
                    birthdays: allEvents.filter { $0.kind == .birthday }.map { (name: $0.title, date: $0.date) }
                )
            ))
            if syncsWidgets {
                WidgetSync.update(couple: couple, me: me, partner: partner, events: allEvents, today: today)
            }
        } catch {
            state = .error(error.userMessageKey)
        }
    }

    static func nextEvent(in events: [CoupleEvent], today: LocalDate) -> UpcomingEvent? {
        events
            .compactMap { event -> UpcomingEvent? in
                guard let date = event.recurrence.nextOccurrence(of: event.date, onOrAfter: today) else { return nil }
                return UpcomingEvent(event: event, date: date, daysRemaining: today.days(until: date))
            }
            .min { $0.date < $1.date }
    }
}
