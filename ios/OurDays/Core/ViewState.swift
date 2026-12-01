import SwiftUI

/// Standard screen state (spec §10.1: idle / loading / content / empty / error).
enum ViewState<Content> {
    case idle
    case loading
    case content(Content)
    case empty
    case error(LocalizedStringKey)

    var content: Content? {
        if case .content(let value) = self { return value }
        return nil
    }
}

/// State of an independent action such as sending a heart (spec §5.8).
/// "sent" means the backend accepted it — never "delivered" or "seen".
enum SendState: Equatable {
    case idle, sending, sent, failed
}

extension Error {
    /// Maps errors to user-facing localization keys. Never exposes raw error text.
    var userMessageKey: LocalizedStringKey {
        switch self as? DomainError {
        case .notPaired: "error.notPaired"
        case .offline: "error.offline"
        case .rateLimited: "error.rateLimited"
        case .notFound: "error.notFound"
        case .conflict: "error.conflict"
        case .permissionDenied: "error.permissionDenied"
        case nil: "error.generic"
        }
    }
}
