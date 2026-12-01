import SwiftUI
import Observation

/// Shared one-tap send logic for Home and Us (spec §5.8).
/// - Duplicate taps are ignored while a send of the same type is in flight.
/// - "sent" means accepted by the backend; the app never claims delivery or "seen".
@MainActor
@Observable
final class InteractionSender {
    private(set) var states: [InteractionType: SendState] = [:]
    var toast: ToastMessage?

    private let repository: InteractionRepository
    private let resetDelay: Duration

    init(repository: InteractionRepository, resetDelay: Duration = .seconds(2)) {
        self.repository = repository
        self.resetDelay = resetDelay
    }

    func state(for type: InteractionType) -> SendState {
        states[type] ?? .idle
    }

    func send(_ type: InteractionType, isPaired: Bool) async {
        guard isPaired else {
            toast = ToastMessage(text: "error.notPaired", isError: true)
            return
        }
        guard state(for: type) != .sending else { return }
        states[type] = .sending
        do {
            try await repository.send(type, clientRequestID: UUID())
            states[type] = .sent
            toast = ToastMessage(text: "interaction.toast.sent")
            try? await Task.sleep(for: resetDelay)
            if states[type] == .sent { states[type] = .idle }
        } catch {
            states[type] = .failed
            toast = ToastMessage(text: error.userMessageKey, isError: true)
        }
    }
}
