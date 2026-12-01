import SwiftUI
import Observation
import OurDaysCore

@MainActor
@Observable
final class UsViewModel {
    enum GoalFilter: String, CaseIterable, Identifiable {
        case all, open, done
        var id: String { rawValue }
        var titleKey: LocalizedStringKey {
            switch self {
            case .all: "goal.filter.all"
            case .open: "goal.filter.open"
            case .done: "goal.filter.done"
            }
        }
    }

    struct Content {
        var couple: Couple
        var me: UserProfile
        var partner: UserProfile?
        var elapsedDays: Int?
        var goals: [Goal]
        var inbox: [Interaction]

        var isPaired: Bool { couple.isPaired && partner != nil }
    }

    private(set) var state: ViewState<Content> = .idle
    var goalFilter: GoalFilter = .all
    var toast: ToastMessage?
    /// Last toggled goal, kept for one-tap undo (spec §5.7).
    private(set) var lastToggledGoalID: String?

    private let coupleRepository: CoupleRepository
    private let goalRepository: GoalRepository
    private let interactionRepository: InteractionRepository
    private let clock: AppClock

    init(coupleRepository: CoupleRepository, goalRepository: GoalRepository, interactionRepository: InteractionRepository, clock: AppClock) {
        self.coupleRepository = coupleRepository
        self.goalRepository = goalRepository
        self.interactionRepository = interactionRepository
        self.clock = clock
    }

    convenience init(container: AppContainer) {
        self.init(
            coupleRepository: container.coupleRepository,
            goalRepository: container.goalRepository,
            interactionRepository: container.interactionRepository,
            clock: container.clock
        )
    }

    func load() async {
        if state.content == nil { state = .loading }
        do {
            let me = try await coupleRepository.currentUser()
            guard let couple = try await coupleRepository.activeCouple() else {
                state = .empty
                return
            }
            var partner: UserProfile?
            if let partnerID = couple.memberIDs.first(where: { $0 != me.id }) {
                partner = try await coupleRepository.profiles(ids: [partnerID]).first
            }
            async let goals = goalRepository.goals()
            async let inbox = interactionRepository.inbox()
            let counter = LoveCounter(startDate: couple.relationshipStartDate, timeZone: couple.timeZone)
            state = .content(Content(
                couple: couple,
                me: me,
                partner: partner,
                elapsedDays: try? counter.elapsedDays(at: clock.now),
                goals: try await goals,
                inbox: try await inbox
            ))
        } catch {
            state = .error(error.userMessageKey)
        }
    }

    var progress: GoalProgress {
        GoalProgress(isDoneFlags: (state.content?.goals ?? []).map(\.isDone))
    }

    var filteredGoals: [Goal] {
        let goals = state.content?.goals ?? []
        switch goalFilter {
        case .all: return goals
        case .open: return goals.filter { !$0.isDone }
        case .done: return goals.filter(\.isDone)
        }
    }

    /// Optimistic toggle with rollback on failure.
    func toggle(_ goal: Goal) async {
        await setDone(goalID: goal.id, isDone: !goal.isDone)
        lastToggledGoalID = goal.id
    }

    func undoLastToggle() async {
        guard let id = lastToggledGoalID, let goal = state.content?.goals.first(where: { $0.id == id }) else { return }
        lastToggledGoalID = nil
        await setDone(goalID: id, isDone: !goal.isDone)
    }

    private func setDone(goalID: String, isDone: Bool) async {
        guard case .content(var content) = state, let index = content.goals.firstIndex(where: { $0.id == goalID }) else { return }
        let previous = content.goals[index]
        content.goals[index].isDone = isDone
        state = .content(content)
        do {
            let saved = try await goalRepository.setDone(goalID: goalID, isDone: isDone)
            replaceGoal(saved)
        } catch {
            replaceGoal(previous)
            toast = ToastMessage(text: error.userMessageKey, isError: true)
        }
    }

    private func replaceGoal(_ goal: Goal) {
        guard case .content(var content) = state, let index = content.goals.firstIndex(where: { $0.id == goal.id }) else { return }
        content.goals[index] = goal
        state = .content(content)
    }
}
