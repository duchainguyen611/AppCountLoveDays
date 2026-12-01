import XCTest
import OurDaysCore
@testable import OurDays

/// 2026-12-01 12:00 in Asia/Ho_Chi_Minh — the spec example "today".
private let specNow = Date(timeIntervalSince1970: 1_796_101_200)
private func d(_ s: String) -> LocalDate { LocalDate(isoString: s)! }

@MainActor
final class HomeViewModelTests: XCTestCase {
    private func makeViewModel(couple: Couple?, memories: [Memory] = SampleData.memories, events: [CoupleEvent] = SampleData.events) -> HomeViewModel {
        HomeViewModel(
            coupleRepository: InMemoryCoupleRepository(user: SampleData.me, couple: couple, profiles: [SampleData.me, SampleData.partner]),
            memoryRepository: InMemoryMemoryRepository(items: memories),
            eventRepository: InMemoryEventRepository(items: events),
            clock: FixedClock(now: specNow)
        )
    }

    func testSpecExampleCounter() async throws {
        let vm = makeViewModel(couple: SampleData.couple)
        await vm.load()
        guard case .content(let content) = vm.state else { return XCTFail("Expected content, got \(vm.state)") }
        XCTAssertEqual(content.elapsedDays, 185)
        XCTAssertEqual(content.breakdown, TogetherBreakdown(years: 0, months: 6, days: 1))
        XCTAssertEqual(content.nextMilestone.milestone.kind, .days(200))
        XCTAssertEqual(content.nextMilestone.daysRemaining, 15)
        XCTAssertTrue(content.isPaired)
        XCTAssertEqual(content.partner?.id, SampleData.partner.id)
        XCTAssertEqual(content.recentMemories.count, 3)
        XCTAssertEqual(content.recentMemories.first?.id, "m4") // newest first
    }

    func testNextEventIsNearestOccurrence() async {
        let vm = makeViewModel(couple: SampleData.couple)
        await vm.load()
        guard case .content(let content) = vm.state else { return XCTFail() }
        // Monthly anniversary on the 30th (2026-12-30) vs Christmas (2026-12-24) → Christmas.
        XCTAssertEqual(content.nextEvent?.event.id, "e1")
        XCTAssertEqual(content.nextEvent?.daysRemaining, 23)
    }

    func testNotSetUpWithoutCouple() async {
        let vm = makeViewModel(couple: nil)
        await vm.load()
        guard case .notSetUp = vm.state else { return XCTFail("Expected notSetUp") }
    }

    func testFutureStartDate() async {
        var couple = SampleData.couple
        couple.relationshipStartDate = d("2026-12-11")
        let vm = makeViewModel(couple: couple)
        await vm.load()
        guard case .startsInFuture(let days) = vm.state else { return XCTFail("Expected startsInFuture") }
        XCTAssertEqual(days, 10)
    }

    func testSoloCoupleIsNotPaired() async {
        let vm = makeViewModel(couple: SampleData.soloCouple)
        await vm.load()
        guard case .content(let content) = vm.state else { return XCTFail() }
        XCTAssertFalse(content.isPaired)
        XCTAssertNil(content.partner)
    }
}

@MainActor
final class InteractionSenderTests: XCTestCase {
    func testSendSucceeds() async {
        let repo = InMemoryInteractionRepository(isPaired: true, latency: .zero)
        let sender = InteractionSender(repository: repo, resetDelay: .zero)
        await sender.send(.loveYou, isPaired: true)
        let count = await repo.sentCount
        XCTAssertEqual(count, 1)
        XCTAssertEqual(sender.state(for: .loveYou), .idle)
        XCTAssertNotNil(sender.toast)
    }

    func testFailureSetsFailedState() async {
        let repo = InMemoryInteractionRepository(isPaired: true, latency: .zero)
        await repo.failNextSend()
        let sender = InteractionSender(repository: repo, resetDelay: .zero)
        await sender.send(.hug, isPaired: true)
        XCTAssertEqual(sender.state(for: .hug), .failed)
        XCTAssertEqual(sender.toast?.isError, true)
    }

    func testNotPairedNeverCallsBackend() async {
        let repo = InMemoryInteractionRepository(isPaired: true, latency: .zero)
        let sender = InteractionSender(repository: repo)
        await sender.send(.kiss, isPaired: false)
        let count = await repo.sentCount
        XCTAssertEqual(count, 0)
        XCTAssertEqual(sender.toast?.isError, true)
    }

    func testDuplicateTapWhileSendingIsIgnored() async {
        let repo = InMemoryInteractionRepository(isPaired: true, latency: .milliseconds(200))
        let sender = InteractionSender(repository: repo, resetDelay: .zero)
        async let first: Void = sender.send(.missYou, isPaired: true)
        try? await Task.sleep(for: .milliseconds(20))
        XCTAssertEqual(sender.state(for: .missYou), .sending)
        await sender.send(.missYou, isPaired: true) // ignored
        await first
        let count = await repo.sentCount
        XCTAssertEqual(count, 1)
    }
}

private actor FailingGoalRepository: GoalRepository {
    let items: [Goal]
    init(items: [Goal]) { self.items = items }
    func goals() async throws -> [Goal] { items }
    func setDone(goalID: String, isDone: Bool) async throws -> Goal { throw DomainError.offline }
    func createGoal(_ draft: GoalDraft) async throws -> Goal { throw DomainError.offline }
    func deleteGoal(id: String) async throws { throw DomainError.offline }
}

@MainActor
final class UsViewModelTests: XCTestCase {
    private func makeViewModel(goals: GoalRepository) -> UsViewModel {
        UsViewModel(
            coupleRepository: InMemoryCoupleRepository(user: SampleData.me, couple: SampleData.couple, profiles: [SampleData.me, SampleData.partner]),
            goalRepository: goals,
            interactionRepository: InMemoryInteractionRepository(received: SampleData.inbox, isPaired: true),
            clock: FixedClock(now: specNow)
        )
    }

    func testProgressAndFilter() async {
        let vm = makeViewModel(goals: InMemoryGoalRepository(items: SampleData.goals))
        await vm.load()
        XCTAssertEqual(vm.progress, GoalProgress(completed: 1, total: 4))
        vm.goalFilter = .done
        XCTAssertEqual(vm.filteredGoals.map(\.id), ["g2"])
        vm.goalFilter = .open
        XCTAssertEqual(vm.filteredGoals.count, 3)
        XCTAssertEqual(vm.state.content?.elapsedDays, 185)
    }

    func testEmptyGoalsHaveNoFraction() async {
        let vm = makeViewModel(goals: InMemoryGoalRepository(items: []))
        await vm.load()
        XCTAssertNil(vm.progress.fraction)
    }

    func testToggleAndUndo() async {
        let vm = makeViewModel(goals: InMemoryGoalRepository(items: SampleData.goals))
        await vm.load()
        let goal = vm.state.content!.goals.first { $0.id == "g1" }!
        await vm.toggle(goal)
        XCTAssertEqual(vm.state.content?.goals.first { $0.id == "g1" }?.isDone, true)
        await vm.undoLastToggle()
        XCTAssertEqual(vm.state.content?.goals.first { $0.id == "g1" }?.isDone, false)
    }

    func testToggleRollsBackOnFailure() async {
        let vm = makeViewModel(goals: FailingGoalRepository(items: SampleData.goals))
        await vm.load()
        let goal = vm.state.content!.goals.first { $0.id == "g1" }!
        await vm.toggle(goal)
        XCTAssertEqual(vm.state.content?.goals.first { $0.id == "g1" }?.isDone, false)
        XCTAssertEqual(vm.toast?.isError, true)
    }
}

@MainActor
final class MemoriesViewModelTests: XCTestCase {
    func testGroupsNewestMonthFirst() {
        let groups = MemoriesViewModel.groupByMonth(SampleData.memories)
        XCTAssertEqual(groups.map(\.id), ["2026-11", "2026-09", "2026-05"])
        XCTAssertEqual(groups.first?.memories.map(\.id), ["m4", "m3"])
    }

    func testMonthGridStartsOnMonday() {
        let vm = MemoriesViewModel(memoryRepository: InMemoryMemoryRepository(), eventRepository: InMemoryEventRepository(), today: d("2026-12-01"))
        // 2026-12-01 is a Tuesday → one leading blank.
        XCTAssertNil(vm.monthGrid[0])
        XCTAssertEqual(vm.monthGrid[1], d("2026-12-01"))
        XCTAssertEqual(vm.monthGrid.compactMap { $0 }.count, 31)
        vm.moveMonth(by: 2)
        XCTAssertEqual(vm.displayedMonth, d("2027-02-01"))
        XCTAssertEqual(vm.monthGrid.compactMap { $0 }.count, 28)
    }

    func testRecurringEventsAppearOnCalendarDays() async {
        let vm = MemoriesViewModel(memoryRepository: InMemoryMemoryRepository(items: SampleData.memories), eventRepository: InMemoryEventRepository(items: SampleData.events), today: d("2026-12-01"))
        await vm.load()
        XCTAssertEqual(vm.events(on: d("2026-12-30")).map(\.id), ["e3"]) // monthly anniversary
        XCTAssertEqual(vm.events(on: d("2027-03-10")).map(\.id), ["e2"]) // yearly birthday
        XCTAssertEqual(vm.memories(on: d("2026-11-20")).map(\.id), ["m3"])
        XCTAssertFalse(vm.hasItems(on: d("2026-12-02")))
    }
}

@MainActor
final class ThemeStoreTests: XCTestCase {
    func testPersistsPerDeviceAndFixedThemesLockScheme() {
        let defaults = UserDefaults(suiteName: "ThemeStoreTests")!
        defaults.removePersistentDomain(forName: "ThemeStoreTests")

        let store = ThemeStore(defaults: defaults)
        XCTAssertEqual(store.themeID, .ourDays)
        XCTAssertNil(store.colorScheme)

        store.appearance = .dark
        XCTAssertEqual(store.colorScheme, .dark)

        store.themeID = .midnightLove
        XCTAssertEqual(store.colorScheme, .dark)
        store.themeID = .sweetLove
        XCTAssertEqual(store.colorScheme, .light)
        XCTAssertTrue(store.isAppearanceLockedByTheme)

        let reloaded = ThemeStore(defaults: defaults)
        XCTAssertEqual(reloaded.themeID, .sweetLove)
        XCTAssertEqual(reloaded.appearance, .dark)
    }
}
