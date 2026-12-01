import XCTest
import OurDaysCore
@testable import OurDays

private let now = Date(timeIntervalSince1970: 1_796_101_200) // 2026-12-01 12:00 ICT

/// Scriptable fake for view-model tests.
private actor FakePairingRepository: PairingRepository {
    var previewResult: Result<InvitePreview, PairingFailure> = .success(FakePairingRepository.samplePreview(solo: false))
    var requestResult: Result<String, PairingFailure> = .success("req1")
    var createdSpaces: [(String, LocalDate, String, String)] = []
    var lastSecret: InviteSecret?
    var lastAcknowledge: Bool?
    var approved: [String] = []
    var statusContinuation: AsyncStream<PairRequestStatus>.Continuation?
    var incomingContinuation: AsyncStream<[PairRequest]>.Continuation?

    static func samplePreview(solo: Bool) -> InvitePreview {
        InvitePreview(inviteID: "inv1", issuerDisplayName: "A", coupleName: "Us", relationshipStartDate: LocalDate(isoString: "2026-05-30")!, expiresAt: now.addingTimeInterval(900), requesterHasSoloSpace: solo)
    }

    func setPreview(_ r: Result<InvitePreview, PairingFailure>) { previewResult = r }

    func createCoupleSpace(displayName: String, startDate: LocalDate, timeZoneIdentifier: String, name: String) async throws -> String {
        createdSpaces.append((displayName, startDate, timeZoneIdentifier, name))
        return "c1"
    }
    func createInvite() async throws -> InviteTicket {
        InviteTicket(inviteID: "inv1", code: "ABC234", token: String(repeating: "a", count: 43), expiresAt: now.addingTimeInterval(900))
    }
    func cancelInvite(id: String) async throws {}
    func previewInvite(_ secret: InviteSecret) async throws -> InvitePreview {
        lastSecret = secret
        return try previewResult.get()
    }
    func requestPair(_ secret: InviteSecret, acknowledgeSoloArchive: Bool) async throws -> String {
        lastAcknowledge = acknowledgeSoloArchive
        return try requestResult.get()
    }
    func cancelPairRequest(id: String) async throws {}
    func approvePair(requestID: String) async throws { approved.append(requestID) }
    func rejectPair(requestID: String) async throws {}
    func unlinkCouple() async throws {}

    nonisolated func incomingRequests() -> AsyncStream<[PairRequest]> {
        AsyncStream { continuation in Task { await self.setIncoming(continuation) } }
    }
    nonisolated func requestStatus(id: String) -> AsyncStream<PairRequestStatus> {
        AsyncStream { continuation in Task { await self.setStatus(continuation) } }
    }
    func setIncoming(_ c: AsyncStream<[PairRequest]>.Continuation) { incomingContinuation = c }
    func setStatus(_ c: AsyncStream<PairRequestStatus>.Continuation) { statusContinuation = c }
}

/// Polls the main actor until `condition` holds (stream delivery is asynchronous).
@MainActor
private func eventually(_ condition: @MainActor () -> Bool, timeout: Duration = .seconds(2)) async {
    let deadline = ContinuousClock.now + timeout
    while !condition() && ContinuousClock.now < deadline {
        try? await Task.sleep(for: .milliseconds(10))
    }
}

final class InviteSecretTests: XCTestCase {
    func testCodeNormalizationMatchesBackend() {
        XCTAssertEqual(InviteSecret.normalizedCode(" ab-c 2d3 "), "ABC2D3")
        XCTAssertNil(InviteSecret.normalizedCode("ABC2D"))
        XCTAssertNil(InviteSecret.normalizedCode("ABC2D0")) // 0 is not in the alphabet
        XCTAssertNil(InviteSecret.normalizedCode("ABCDEFG"))
    }

    func testQRPayloadParsing() {
        let token = String(repeating: "x", count: 43)
        let ticket = InviteTicket(inviteID: "i", code: "ABC234", token: token, expiresAt: now)
        XCTAssertEqual(InviteSecret.fromQRPayload(ticket.qrPayload), .token(token))
        XCTAssertNil(InviteSecret.fromQRPayload("https://evil.example/pair?t=\(token)"))
        XCTAssertNil(InviteSecret.fromQRPayload("ourdays://pair?t=short"))
    }

    func testServerReasonMapping() {
        XCTAssertEqual(PairingFailure(serverReason: "invite-expired").reason, .inviteExpired)
        XCTAssertEqual(PairingFailure(serverReason: "solo-space-exists").reason, .soloSpaceExists)
        XCTAssertEqual(PairingFailure(serverReason: "something-new").reason, .unknown)
        XCTAssertEqual(PairingFailure(serverReason: nil).reason, .unknown)
    }
}

@MainActor
final class JoinInviteViewModelTests: XCTestCase {
    func testInvalidCodeNeverCallsBackend() async {
        let repo = FakePairingRepository()
        let vm = JoinInviteViewModel(repository: repo)
        vm.codeInput = "12"
        await vm.submitCode()
        XCTAssertNotNil(vm.errorKey)
        XCTAssertEqual(vm.step, .enterCode)
        let secret = await repo.lastSecret
        XCTAssertNil(secret)
    }

    func testPreviewConfirmAndApproval() async {
        let repo = FakePairingRepository()
        let vm = JoinInviteViewModel(repository: repo)
        vm.codeInput = "abc-234"
        await vm.submitCode()
        let secret = await repo.lastSecret
        XCTAssertEqual(secret, .code("ABC234"))
        guard case .preview = vm.step else { return XCTFail("expected preview") }

        await vm.confirm()
        XCTAssertEqual(vm.step, .waiting(requestID: "req1"))

        var continuation = await repo.statusContinuation
        for _ in 0..<100 where continuation == nil {
            try? await Task.sleep(for: .milliseconds(10))
            continuation = await repo.statusContinuation
        }
        continuation?.yield(.approved)
        await eventually { vm.step == .approved }
        XCTAssertEqual(vm.step, .approved)
    }

    func testSoloSpaceRequiresAcknowledgement() async {
        let repo = FakePairingRepository()
        await repo.setPreview(.success(FakePairingRepository.samplePreview(solo: true)))
        let vm = JoinInviteViewModel(repository: repo)
        vm.codeInput = "ABC234"
        await vm.submitCode()
        await vm.confirm()
        guard case .preview = vm.step else { return XCTFail("must stay on preview") }
        let ackBefore = await repo.lastAcknowledge
        XCTAssertNil(ackBefore, "backend not called without acknowledgement")

        vm.acknowledgeSoloArchive = true
        await vm.confirm()
        let ackAfter = await repo.lastAcknowledge
        XCTAssertEqual(ackAfter, true)
    }

    func testServerErrorIsShownAndStepUnchanged() async {
        let repo = FakePairingRepository()
        await repo.setPreview(.failure(PairingFailure(.inviteExpired)))
        let vm = JoinInviteViewModel(repository: repo)
        vm.codeInput = "ABC234"
        await vm.submitCode()
        XCTAssertEqual(vm.step, .enterCode)
        XCTAssertNotNil(vm.errorKey)
    }

    func testScannedGarbageIsRejected() async {
        let vm = JoinInviteViewModel(repository: FakePairingRepository())
        await vm.handleScanned("not a link")
        XCTAssertNotNil(vm.errorKey)
        XCTAssertEqual(vm.step, .enterCode)
    }
}

@MainActor
final class CreateInviteViewModelTests: XCTestCase {
    func testCountdownAndApproval() async {
        let repo = FakePairingRepository()
        let vm = CreateInviteViewModel(repository: repo, clock: FixedClock(now: now))
        await vm.generate()
        XCTAssertEqual(vm.ticket?.code, "ABC234")
        XCTAssertEqual(vm.secondsRemaining(at: now), 900)
        XCTAssertEqual(vm.secondsRemaining(at: now.addingTimeInterval(899.5)), 1)
        XCTAssertTrue(vm.isExpired(at: now.addingTimeInterval(900)))

        var continuation = await repo.incomingContinuation
        for _ in 0..<100 where continuation == nil {
            try? await Task.sleep(for: .milliseconds(10))
            continuation = await repo.incomingContinuation
        }
        let request = PairRequest(id: "req1", requesterDisplayName: "B", status: .pending, expiresAt: now.addingTimeInterval(600))
        let stale = PairRequest(id: "old", requesterDisplayName: "C", status: .pending, expiresAt: now.addingTimeInterval(-1))
        continuation?.yield([request, stale])
        await eventually { !vm.requests.isEmpty }
        XCTAssertEqual(vm.requests.map(\.id), ["req1"], "expired requests are hidden")

        await vm.approve(request)
        XCTAssertTrue(vm.didPair)
        let approved = await repo.approved
        XCTAssertEqual(approved, ["req1"])
    }
}

@MainActor
final class SetupSpaceViewModelTests: XCTestCase {
    func testValidationAndSave() async {
        let repo = FakePairingRepository()
        let vm = SetupSpaceViewModel(repository: repo, clock: FixedClock(now: now))
        XCTAssertFalse(vm.canSave, "display name required")
        vm.displayName = "  Bạn  "
        vm.timeZoneIdentifier = "Asia/Ho_Chi_Minh"
        vm.startDate = Date(timeIntervalSince1970: 1_780_099_200) // 2026-05-30T00:00Z → 07:00 ICT
        XCTAssertTrue(vm.canSave)
        XCTAssertEqual(vm.startLocalDate, LocalDate(isoString: "2026-05-30"))

        let ok = await vm.save()
        XCTAssertTrue(ok)
        let spaces = await repo.createdSpaces
        XCTAssertEqual(spaces.first?.0, "Bạn")
        XCTAssertEqual(spaces.first?.1, LocalDate(isoString: "2026-05-30"))
        XCTAssertEqual(spaces.first?.2, "Asia/Ho_Chi_Minh")
        XCTAssertFalse(spaces.first?.3.isEmpty ?? true, "default couple name used")
    }

    func testFutureStartDateNotAllowed() {
        let vm = SetupSpaceViewModel(repository: FakePairingRepository(), clock: FixedClock(now: now))
        vm.displayName = "A"
        vm.startDate = now.addingTimeInterval(3 * 86_400)
        XCTAssertFalse(vm.canSave)
    }
}

@MainActor
final class SessionStoreTests: XCTestCase {
    private func defaults(onboarded: Bool) -> UserDefaults {
        let d = UserDefaults(suiteName: "SessionStoreTests")!
        d.removePersistentDomain(forName: "SessionStoreTests")
        d.set(onboarded, forKey: SessionStore.onboardingKey)
        return d
    }

    private func couples(_ couple: Couple?) -> CoupleRepository {
        InMemoryCoupleRepository(user: SampleData.me, couple: couple, profiles: [SampleData.me])
    }

    func testFirstLaunchShowsOnboarding() async {
        let s = SessionStore(auth: InMemoryAuthService(), coupleRepository: couples(nil), defaults: defaults(onboarded: false))
        await s.start()
        XCTAssertEqual(s.phase, .onboarding)
        await s.completeOnboarding()
        XCTAssertEqual(s.phase, .signedOut)
    }

    func testSignedInWithoutSpaceNeedsSpace() async {
        let s = SessionStore(auth: InMemoryAuthService(user: AuthUser(uid: "u")), coupleRepository: couples(nil), defaults: defaults(onboarded: true))
        await s.start()
        XCTAssertEqual(s.phase, .needsSpace)
    }

    func testSignInThenReady() async {
        let s = SessionStore(auth: InMemoryAuthService(), coupleRepository: couples(SampleData.couple), defaults: defaults(onboarded: true))
        await s.start()
        XCTAssertEqual(s.phase, .signedOut)
        await s.didSignIn(AuthUser(uid: "u"))
        XCTAssertEqual(s.phase, .ready)
        await s.signOut()
        XCTAssertEqual(s.phase, .signedOut)
        XCTAssertNil(s.user)
    }
}
