import Foundation
import OurDaysCore
import WatchConnectivity

/// iPhone side of the Apple Watch companion: pushes the widget snapshot as application context and
/// relays quick interactions from the watch to the backend (spec F23).
final class WatchSync: NSObject, WCSessionDelegate, @unchecked Sendable {
    static let shared = WatchSync()
    private var interactions: InteractionRepository?

    func start(interactions: InteractionRepository) {
        self.interactions = interactions
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func push(_ snapshot: WidgetSnapshot?) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated, WCSession.default.isPaired else { return }
        if let snapshot, let data = try? JSONEncoder().encode(snapshot) {
            try? WCSession.default.updateApplicationContext(["snapshot": data])
        } else {
            try? WCSession.default.updateApplicationContext(["cleared": true])
        }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        guard let raw = message["interaction"] as? String, let type = InteractionType(rawValue: raw), let interactions else {
            replyHandler(["ok": false])
            return
        }
        Task {
            do {
                try await interactions.send(type, clientRequestID: UUID())
                replyHandler(["ok": true])
            } catch {
                replyHandler(["ok": false])
            }
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        push(WidgetSnapshotStore.load())
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { WCSession.default.activate() }
}
