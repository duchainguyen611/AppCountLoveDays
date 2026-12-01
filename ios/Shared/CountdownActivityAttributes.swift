import ActivityKit
import Foundation

/// Short-lived countdown shown on the Lock Screen and Dynamic Island (spec F22, §7).
/// Compiled into both the app (starts it) and the widget extension (renders it).
struct CountdownActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var target: Date
    }

    /// User-visible title (event name), shown only on this device.
    var title: String
}
