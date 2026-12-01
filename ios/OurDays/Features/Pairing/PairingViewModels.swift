import SwiftUI
import Observation
import OurDaysCore

/// Create a couple space: names, start date (shared), timezone (spec §5.2).
@MainActor
@Observable
final class SetupSpaceViewModel {
    var displayName: String
    var coupleName = ""
    var startDate: Date
    var timeZoneIdentifier: String
    private(set) var isSaving = false
    private(set) var errorKey: LocalizedStringKey?

    private let repository: PairingRepository
    private let clock: AppClock

    init(repository: PairingRepository, clock: AppClock, suggestedName: String? = nil) {
        self.repository = repository
        self.clock = clock
        self.displayName = suggestedName ?? ""
        self.startDate = clock.now
        self.timeZoneIdentifier = TimeZone.current.identifier
    }

    var timeZone: TimeZone { TimeZone(identifier: timeZoneIdentifier) ?? .current }

    /// The start date as a calendar date in the chosen timezone (stored as YYYY-MM-DD).
    var startLocalDate: LocalDate { LocalDate(startDate, in: timeZone) }

    /// Future dates are not allowed (spec §5.3).
    var latestAllowedDate: Date { clock.now }

    var canSave: Bool {
        !trimmed(displayName).isEmpty && trimmed(displayName).count <= 60
            && trimmed(coupleName).count <= 60
            && startLocalDate <= LocalDate(clock.now, in: timeZone)
            && !isSaving
    }

    /// Returns true on success.
    func save() async -> Bool {
        guard canSave else { return false }
        isSaving = true
        errorKey = nil
        defer { isSaving = false }
        do {
            let name = trimmed(coupleName).isEmpty ? String(localized: "setup.defaultCoupleName") : trimmed(coupleName)
            _ = try await repository.createCoupleSpace(
                displayName: trimmed(displayName),
                startDate: startLocalDate,
                timeZoneIdentifier: timeZoneIdentifier,
                name: name
            )
            return true
        } catch {
            errorKey = error.pairingMessageKey
            return false
        }
    }

    private func trimmed(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
}

/// Issuer side: show code + QR with countdown, listen for requests, approve / reject.
@MainActor
@Observable
final class CreateInviteViewModel {
    private(set) var ticket: InviteTicket?
    private(set) var isLoading = false
    private(set) var errorKey: LocalizedStringKey?
    private(set) var requests: [PairRequest] = []
    private(set) var busyRequestID: String?
    private(set) var didPair = false

    private let repository: PairingRepository
    private let clock: AppClock
    private var listenTask: Task<Void, Never>?

    init(repository: PairingRepository, clock: AppClock) {
        self.repository = repository
        self.clock = clock
    }

    func secondsRemaining(at now: Date) -> Int {
        guard let ticket else { return 0 }
        return max(0, Int(ticket.expiresAt.timeIntervalSince(now).rounded(.up)))
    }

    func isExpired(at now: Date) -> Bool { ticket != nil && secondsRemaining(at: now) == 0 }

    func generate() async {
        isLoading = true
        errorKey = nil
        defer { isLoading = false }
        do {
            ticket = try await repository.createInvite()
            startListening()
        } catch {
            errorKey = error.pairingMessageKey
        }
    }

    func cancel() async {
        listenTask?.cancel()
        guard let ticket, !didPair else { return }
        try? await repository.cancelInvite(id: ticket.inviteID)
        self.ticket = nil
    }

    func approve(_ request: PairRequest) async {
        busyRequestID = request.id
        defer { busyRequestID = nil }
        do {
            try await repository.approvePair(requestID: request.id)
            didPair = true
            listenTask?.cancel()
        } catch {
            errorKey = error.pairingMessageKey
        }
    }

    func reject(_ request: PairRequest) async {
        busyRequestID = request.id
        defer { busyRequestID = nil }
        do {
            try await repository.rejectPair(requestID: request.id)
            requests.removeAll { $0.id == request.id }
            ticket = nil // the invite is cancelled; a new code is needed
        } catch {
            errorKey = error.pairingMessageKey
        }
    }

    private func startListening() {
        listenTask?.cancel()
        let stream = repository.incomingRequests()
        listenTask = Task { [weak self] in
            for await list in stream {
                guard let self, !Task.isCancelled else { return }
                self.requests = list.filter { $0.status == .pending && $0.expiresAt > self.clock.now }
            }
        }
    }
}

/// Requester side: enter code / scan QR → preview → confirm → wait for approval.
@MainActor
@Observable
final class JoinInviteViewModel {
    enum Step: Equatable {
        case enterCode
        case preview(InvitePreview)
        case waiting(requestID: String)
        case approved
        case rejected
    }

    var codeInput = ""
    var acknowledgeSoloArchive = false
    private(set) var step: Step = .enterCode
    private(set) var isLoading = false
    private(set) var errorKey: LocalizedStringKey?

    private let repository: PairingRepository
    private var secret: InviteSecret?
    private var statusTask: Task<Void, Never>?

    init(repository: PairingRepository) {
        self.repository = repository
    }

    var normalizedCode: String? { InviteSecret.normalizedCode(codeInput) }

    func submitCode() async {
        guard let code = normalizedCode else {
            errorKey = "pairing.error.invalidCode"
            return
        }
        await preview(.code(code))
    }

    /// Called by the QR scanner.
    func handleScanned(_ payload: String) async {
        guard let secret = InviteSecret.fromQRPayload(payload) else {
            errorKey = "pairing.error.invalidQR"
            return
        }
        await preview(secret)
    }

    func confirm() async {
        guard case .preview(let preview) = step, let secret else { return }
        if preview.requesterHasSoloSpace && !acknowledgeSoloArchive {
            errorKey = "pairing.error.soloSpaceExists"
            return
        }
        isLoading = true
        errorKey = nil
        defer { isLoading = false }
        do {
            let requestID = try await repository.requestPair(secret, acknowledgeSoloArchive: acknowledgeSoloArchive)
            step = .waiting(requestID: requestID)
            watch(requestID)
        } catch {
            errorKey = error.pairingMessageKey
        }
    }

    func cancelRequest() async {
        statusTask?.cancel()
        if case .waiting(let id) = step {
            try? await repository.cancelPairRequest(id: id)
        }
        reset()
    }

    func reset() {
        statusTask?.cancel()
        step = .enterCode
        secret = nil
        acknowledgeSoloArchive = false
        errorKey = nil
    }

    private func preview(_ secret: InviteSecret) async {
        isLoading = true
        errorKey = nil
        defer { isLoading = false }
        do {
            let preview = try await repository.previewInvite(secret)
            self.secret = secret
            step = .preview(preview)
        } catch {
            errorKey = error.pairingMessageKey
        }
    }

    private func watch(_ requestID: String) {
        statusTask?.cancel()
        let stream = repository.requestStatus(id: requestID)
        statusTask = Task { [weak self] in
            for await status in stream {
                guard let self, !Task.isCancelled else { return }
                switch status {
                case .pending: break
                case .approved: self.step = .approved
                case .rejected, .cancelled: self.step = .rejected
                }
            }
        }
    }
}
