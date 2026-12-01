import Foundation

/// Features not implemented yet are hidden in Release instead of showing dead buttons (spec §16).
/// In Debug they appear disabled with a "coming soon" label so the navigation can be reviewed.
enum Feature: CaseIterable {
    case memoryEditor, mediaUpload, eventEditor, goalEditor, journal
    case pairing, interactionsBackend, inbox, localNotifications
    case loveLetter // V2

    /// Phase that is expected to deliver the feature (docs/ROADMAP.md).
    var phase: Int {
        switch self {
        case .pairing: 2
        case .memoryEditor, .mediaUpload, .eventEditor, .goalEditor, .journal: 3
        case .interactionsBackend, .inbox, .localNotifications: 4
        case .loveLetter: 6
        }
    }
}

enum FeatureFlags {
    static func isEnabled(_ feature: Feature) -> Bool {
        switch feature {
        case .pairing:
            true
        case .memoryEditor, .mediaUpload, .eventEditor, .goalEditor, .journal,
             .interactionsBackend, .inbox, .localNotifications, .loveLetter:
            false
        }
    }

    static var showsUnfinishedFeatures: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }

    /// Whether an entry point for `feature` should be rendered at all.
    static func isVisible(_ feature: Feature) -> Bool {
        isEnabled(feature) || (showsUnfinishedFeatures && feature != .loveLetter)
    }
}
