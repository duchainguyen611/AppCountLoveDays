import SwiftUI
import Observation
import OurDaysCore

@MainActor
@Observable
final class MemoriesViewModel {
    struct MonthGroup: Identifiable, Equatable {
        let year: Int
        let month: Int
        let memories: [Memory]
        var id: String { String(format: "%04d-%02d", year, month) }
    }

    struct Content {
        var groups: [MonthGroup]
        var memories: [Memory]
        var events: [CoupleEvent]
    }

    private(set) var state: ViewState<Content> = .idle
    var displayedMonth: LocalDate
    var selectedDate: LocalDate

    private let memoryRepository: MemoryRepository
    private let eventRepository: EventRepository

    init(memoryRepository: MemoryRepository, eventRepository: EventRepository, today: LocalDate) {
        self.memoryRepository = memoryRepository
        self.eventRepository = eventRepository
        self.displayedMonth = LocalDate(year: today.year, month: today.month, day: 1)!
        self.selectedDate = today
    }

    convenience init(container: AppContainer) {
        self.init(
            memoryRepository: container.memoryRepository,
            eventRepository: container.eventRepository,
            today: LocalDate(container.clock.now, in: .current)
        )
    }

    func load() async {
        if state.content == nil { state = .loading }
        do {
            async let memories = memoryRepository.memories()
            async let events = eventRepository.events()
            let (m, e) = try await (memories, events)
            state = m.isEmpty && e.isEmpty
                ? .empty
                : .content(Content(groups: Self.groupByMonth(m), memories: m, events: e))
        } catch {
            state = .error(error.userMessageKey)
        }
    }

    /// Newest month first, newest memory first inside a month (spec §5.4).
    static func groupByMonth(_ memories: [Memory]) -> [MonthGroup] {
        let grouped = Dictionary(grouping: memories) { YearMonth(year: $0.occurredOn.year, month: $0.occurredOn.month) }
        return grouped
            .sorted { $0.key > $1.key }
            .map { key, items in
                MonthGroup(year: key.year, month: key.month, memories: items.sorted { $0.occurredOn > $1.occurredOn })
            }
    }

    // MARK: Calendar

    func moveMonth(by delta: Int) {
        displayedMonth = displayedMonth.adding(months: delta)
    }

    func goToToday(_ today: LocalDate) {
        displayedMonth = LocalDate(year: today.year, month: today.month, day: 1)!
        selectedDate = today
    }

    /// Days of the displayed month, padded with `nil` so weeks start on Monday.
    var monthGrid: [LocalDate?] {
        let first = displayedMonth
        let leading = first.isoWeekday - 1
        let count = LocalDate.daysInMonth(year: first.year, month: first.month)
        return Array(repeating: nil, count: leading) + (0..<count).map { first.adding(days: $0) }
    }

    func events(on date: LocalDate) -> [CoupleEvent] {
        state.content?.events.filter { $0.recurrence.nextOccurrence(of: $0.date, onOrAfter: date) == date } ?? []
    }

    func memories(on date: LocalDate) -> [Memory] {
        state.content?.memories.filter { $0.occurredOn == date } ?? []
    }

    func hasItems(on date: LocalDate) -> Bool {
        !events(on: date).isEmpty || !memories(on: date).isEmpty
    }
}

private struct YearMonth: Hashable, Comparable {
    let year: Int
    let month: Int
    static func < (l: YearMonth, r: YearMonth) -> Bool { (l.year, l.month) < (r.year, r.month) }
}
