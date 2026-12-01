import Foundation

/// Completed / total progress for Couple Goals. Never divides by zero.
public struct GoalProgress: Equatable, Sendable {
    public let completed: Int
    public let total: Int

    public init(completed: Int, total: Int) {
        precondition(total >= 0 && completed >= 0 && completed <= total, "Invalid goal progress")
        self.completed = completed
        self.total = total
    }

    public init<S: Sequence>(isDoneFlags: S) where S.Element == Bool {
        var done = 0, total = 0
        for flag in isDoneFlags {
            total += 1
            if flag { done += 1 }
        }
        self.init(completed: done, total: total)
    }

    public var isEmpty: Bool { total == 0 }

    /// 0...1, or `nil` when there are no goals (UI shows an empty state instead of 0%).
    public var fraction: Double? {
        total == 0 ? nil : Double(completed) / Double(total)
    }
}
