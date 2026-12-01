import OurDaysCore
import SwiftUI
import WatchConnectivity

// Apple Watch companion (spec F23, Phase 7): day count + quick interactions.
// Data arrives from the iPhone via WatchConnectivity (application context); sending an interaction
// asks the iPhone to call the backend, so no credentials live on the watch.

@main
struct OurDaysWatchApp: App {
    @State private var model = WatchModel()

    var body: some Scene {
        WindowGroup {
            WatchHomeView(model: model)
        }
    }
}

@MainActor
@Observable
final class WatchModel: NSObject, WCSessionDelegate {
    static let snapshotKey = "watch.snapshot"
    private(set) var snapshot: WidgetSnapshot?
    private(set) var status: LocalizedStringKey?

    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: Self.snapshotKey) {
            snapshot = try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
        }
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    func send(_ type: String) {
        guard WCSession.default.isReachable else {
            status = "watch.phoneUnreachable"
            return
        }
        status = "watch.sending"
        WCSession.default.sendMessage(["interaction": type], replyHandler: { reply in
            let ok = reply["ok"] as? Bool ?? false
            Task { @MainActor in self.status = ok ? "watch.sent" : "watch.failed" }
        }, errorHandler: { _ in
            Task { @MainActor in self.status = "watch.failed" }
        })
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let context = session.receivedApplicationContext
        Task { @MainActor in self.apply(context) }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        Task { @MainActor in self.apply(applicationContext) }
    }

    private func apply(_ context: [String: Any]) {
        guard let data = context["snapshot"] as? Data else {
            if context["cleared"] as? Bool == true {
                snapshot = nil
                UserDefaults.standard.removeObject(forKey: Self.snapshotKey)
            }
            return
        }
        snapshot = try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
        UserDefaults.standard.set(data, forKey: Self.snapshotKey)
    }
}

struct WatchHomeView: View {
    let model: WatchModel

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                if let s = model.snapshot, let days = s.elapsedDays(at: Date()) {
                    Image(systemName: "heart.fill").foregroundStyle(.pink)
                    Text(days, format: .number)
                        .font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())
                    Text("home.counter.unit").font(.footnote)
                    Divider()
                    HStack {
                        quick("heart.fill", "loveYou")
                        quick("figure.2.arms.open", "hug")
                        quick("cloud.heavyrain.fill", "missYou")
                    }
                    if let status = model.status {
                        Text(status).font(.footnote).foregroundStyle(.secondary)
                    }
                } else {
                    Text("watch.openPhone").multilineTextAlignment(.center)
                }
            }
        }
    }

    private func quick(_ icon: String, _ type: String) -> some View {
        Button { model.send(type) } label: { Image(systemName: icon) }
            .accessibilityLabel(Text(verbatim: type))
    }
}
