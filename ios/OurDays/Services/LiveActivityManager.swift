import ActivityKit
import Foundation

/// Starts short countdowns only (spec §7: "không chạy vô thời hạn"). iOS keeps an activity active
/// for at most 8 hours, so we only offer it when the target is within that window; it ends itself
/// shortly after the target. Devices without Live Activities simply don't show the button.
@MainActor
enum LiveActivityManager {
    static let maxLead: TimeInterval = 8 * 3600

    static func canStart(target: Date, now: Date = Date()) -> Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled && target > now && target.timeIntervalSince(now) <= maxLead
    }

    @discardableResult
    static func start(title: String, target: Date) -> Bool {
        guard canStart(target: target) else { return false }
        endAll()
        let content = ActivityContent(state: CountdownActivityAttributes.ContentState(target: target), staleDate: target.addingTimeInterval(15 * 60))
        do {
            _ = try Activity.request(attributes: CountdownActivityAttributes(title: title), content: content)
            return true
        } catch {
            return false
        }
    }

    static func endAll() {
        for activity in Activity<CountdownActivityAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
