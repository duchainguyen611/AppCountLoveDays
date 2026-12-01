import SwiftUI
import OurDaysCore

/// Signed in without a couple space: create, join with a code, or use solo first (spec §4, §5.2).
struct SpaceChoiceView: View {
    let container: AppContainer
    let onDone: () async -> Void
    @Environment(\.palette) private var palette
    @Environment(SessionStore.self) private var session

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    Text("space.choice.title")
                        .font(.odEmotionalTitle)
                        .foregroundStyle(palette.textPrimary)
                    Text("space.choice.message")
                        .font(.odBody)
                        .foregroundStyle(palette.textSecondary)

                    NavigationLink {
                        SetupSpaceView(container: container, inviteAfterSave: true, onDone: onDone)
                    } label: {
                        choice("heart.circle.fill", "space.choice.create", "space.choice.create.detail")
                    }
                    NavigationLink {
                        JoinInviteView(container: container, onPaired: onDone)
                    } label: {
                        choice("qrcode.viewfinder", "space.choice.join", "space.choice.join.detail")
                    }
                    NavigationLink {
                        SetupSpaceView(container: container, inviteAfterSave: false, onDone: onDone)
                    } label: {
                        choice("person.fill", "space.choice.solo", "space.choice.solo.detail")
                    }
                }
                .buttonStyle(.plain)
                .padding(Spacing.screen)
            }
            .odScreenBackground()
            .navigationDestination(isPresented: Binding(get: { session.pendingInvitePayload != nil }, set: { if !$0 { session.pendingInvitePayload = nil } })) {
                JoinInviteView(container: container, initialPayload: session.pendingInvitePayload, onPaired: onDone)
            }
        }
    }

    private func choice(_ icon: String, _ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(palette.action)
                .frame(width: Metrics.minTouch)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(title).font(.odCardTitle).foregroundStyle(palette.textPrimary)
                Text(detail).font(.odCaption).foregroundStyle(palette.textSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(palette.textSecondary).accessibilityHidden(true)
        }
        .odCard()
        .accessibilityElement(children: .combine)
    }
}

/// Profile + shared start date (spec §5.2). Start date cannot be in the future.
struct SetupSpaceView: View {
    let container: AppContainer
    let inviteAfterSave: Bool
    let onDone: () async -> Void

    @State private var viewModel: SetupSpaceViewModel
    @State private var showsInvite = false

    init(container: AppContainer, inviteAfterSave: Bool, onDone: @escaping () async -> Void) {
        self.container = container
        self.inviteAfterSave = inviteAfterSave
        self.onDone = onDone
        _viewModel = State(initialValue: SetupSpaceViewModel(repository: container.pairingRepository, clock: container.clock))
    }

    var body: some View {
        Form {
            Section("setup.section.you") {
                TextField("setup.displayName", text: $viewModel.displayName)
                    .textContentType(.nickname)
            }
            Section {
                TextField("setup.coupleName", text: $viewModel.coupleName)
                DatePicker("setup.startDate", selection: $viewModel.startDate, in: ...viewModel.latestAllowedDate, displayedComponents: .date)
                LabeledContent("setup.timezone", value: viewModel.timeZoneIdentifier)
            } header: {
                Text("setup.section.couple")
            } footer: {
                Text("setup.startDate.footer")
            }
            if let error = viewModel.errorKey {
                Section { Text(error).foregroundStyle(.red) }
            }
            Section {
                Button {
                    Task {
                        if await viewModel.save() {
                            if inviteAfterSave { showsInvite = true } else { await onDone() }
                        }
                    }
                } label: {
                    if viewModel.isSaving { ProgressView() } else { Text("common.continue") }
                }
                .buttonStyle(.odPrimary)
                .disabled(!viewModel.canSave)
                .listRowBackground(Color.clear)
            }
        }
        .odScreenBackground()
        .navigationTitle("setup.title")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $showsInvite) {
            CreateInviteView(container: container, onPaired: onDone, onSkip: onDone)
        }
    }
}

/// Issuer: code + QR with expiry countdown; incoming request approval (spec §5.2, §11.1).
struct CreateInviteView: View {
    let onPaired: () async -> Void
    let onSkip: (() async -> Void)?

    @Environment(\.palette) private var palette
    @State private var viewModel: CreateInviteViewModel

    init(container: AppContainer, onPaired: @escaping () async -> Void, onSkip: (() async -> Void)? = nil) {
        self.onPaired = onPaired
        self.onSkip = onSkip
        _viewModel = State(initialValue: CreateInviteViewModel(repository: container.pairingRepository, clock: container.clock))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.md) {
                if let ticket = viewModel.ticket {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        ticketCard(ticket, now: context.date)
                    }
                } else if viewModel.isLoading {
                    LoadingSkeleton(height: 360)
                } else {
                    Button("pairing.invite.generate") { Task { await viewModel.generate() } }
                        .buttonStyle(.odPrimary)
                }

                if let error = viewModel.errorKey {
                    Text(error).font(.odCaption).foregroundStyle(palette.action)
                }

                ForEach(viewModel.requests) { request in
                    requestCard(request)
                }

                if let onSkip {
                    Button("pairing.invite.later") { Task { await onSkip() } }
                        .buttonStyle(.odSecondary)
                }
            }
            .padding(Spacing.screen)
        }
        .odScreenBackground()
        .navigationTitle("pairing.invite.title")
        .navigationBarTitleDisplayMode(.inline)
        .task { if viewModel.ticket == nil { await viewModel.generate() } }
        .onChange(of: viewModel.didPair) { _, paired in
            if paired { Task { await onPaired() } }
        }
        .onDisappear { Task { await viewModel.cancel() } }
    }

    private func ticketCard(_ ticket: InviteTicket, now: Date) -> some View {
        let remaining = viewModel.secondsRemaining(at: now)
        return VStack(spacing: Spacing.md) {
            Text("pairing.invite.instructions")
                .font(.odBody)
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
            Text(verbatim: ticket.code.map(String.init).joined(separator: " "))
                .font(.odCounter(size: 40))
                .foregroundStyle(palette.textPrimary)
                .textSelection(.enabled)
                .accessibilityLabel(Text(verbatim: ticket.code.map(String.init).joined(separator: ", ")))
            QRCodeView(payload: ticket.qrPayload)
                .frame(maxWidth: 220)
            if remaining > 0 {
                Text("pairing.invite.expiresIn \(remaining / 60) \(String(format: "%02d", remaining % 60))")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(palette.textSecondary)
                HStack(spacing: Spacing.sm) {
                    Button("pairing.invite.copy") { UIPasteboard.general.string = ticket.code }
                        .buttonStyle(.odSecondary)
                    ShareLink(item: String(localized: "pairing.invite.shareText \(ticket.code)")) {
                        Text("pairing.invite.share")
                    }
                    .buttonStyle(.odSecondary)
                }
            } else {
                Text("pairing.error.expired").font(.subheadline).foregroundStyle(palette.textSecondary)
                Button("pairing.invite.generate") { Task { await viewModel.generate() } }
                    .buttonStyle(.odPrimary)
            }
        }
        .odCard(padding: Spacing.lg)
    }

    private func requestCard(_ request: PairRequest) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("pairing.request.incoming \(request.requesterDisplayName)")
                .font(.odCardTitle)
                .foregroundStyle(palette.textPrimary)
            HStack(spacing: Spacing.sm) {
                Button("pairing.request.reject") { Task { await viewModel.reject(request) } }
                    .buttonStyle(.odSecondary)
                Button("pairing.request.approve") { Task { await viewModel.approve(request) } }
                    .buttonStyle(.odPrimary)
            }
            .disabled(viewModel.busyRequestID != nil)
        }
        .odCard()
    }
}

/// Requester: enter code or scan QR → preview → confirm → wait (spec §5.2, §11.1 steps 3–4).
struct JoinInviteView: View {
    let onPaired: () async -> Void

    @Environment(\.palette) private var palette
    @State private var viewModel: JoinInviteViewModel
    @State private var showsScanner = false
    /// QR payload received via deep link (Camera app → ourdays://pair?t=…).
    private let initialPayload: String?

    init(container: AppContainer, initialPayload: String? = nil, onPaired: @escaping () async -> Void) {
        self.onPaired = onPaired
        self.initialPayload = initialPayload
        _viewModel = State(initialValue: JoinInviteViewModel(repository: container.pairingRepository))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                switch viewModel.step {
                case .enterCode: enterCode
                case .preview(let preview): previewCard(preview)
                case .waiting: waiting
                case .approved: approved
                case .rejected: rejected
                }
                if let error = viewModel.errorKey {
                    Text(error).font(.odCaption).foregroundStyle(palette.action)
                }
            }
            .padding(Spacing.screen)
        }
        .odScreenBackground()
        .navigationTitle("pairing.join.title")
        .task {
            if let initialPayload, viewModel.step == .enterCode { await viewModel.handleScanned(initialPayload) }
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showsScanner) {
            QRScannerView { payload in
                showsScanner = false
                Task { await viewModel.handleScanned(payload) }
            }
            .ignoresSafeArea()
        }
    }

    private var enterCode: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("pairing.join.instructions").font(.odBody).foregroundStyle(palette.textSecondary)
            TextField("pairing.join.placeholder", text: $viewModel.codeInput)
                .font(.odCounter(size: 32))
                .multilineTextAlignment(.center)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .padding(Spacing.md)
                .background(palette.surface, in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
                .accessibilityIdentifier("pairing.codeField")
            Button {
                Task { await viewModel.submitCode() }
            } label: {
                if viewModel.isLoading { ProgressView() } else { Text("common.continue") }
            }
            .buttonStyle(.odPrimary)
            .disabled(viewModel.normalizedCode == nil || viewModel.isLoading)

            if QRScannerView.isAvailable {
                Button {
                    showsScanner = true
                } label: {
                    Label("pairing.join.scan", systemImage: "qrcode.viewfinder")
                }
                .buttonStyle(.odSecondary)
            }
        }
    }

    private func previewCard(_ preview: InvitePreview) -> some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack(spacing: Spacing.sm) {
                CoupleAvatar(name: preview.issuerDisplayName)
                VStack(alignment: .leading) {
                    Text(verbatim: preview.issuerDisplayName).font(.odCardTitle).foregroundStyle(palette.textPrimary)
                    Text(verbatim: preview.coupleName).font(.odCaption).foregroundStyle(palette.textSecondary)
                }
            }
            Text("home.counter.since \(preview.relationshipStartDate.displayString)")
                .font(.subheadline)
                .foregroundStyle(palette.textSecondary)
            Text("pairing.join.startDateNote").font(.odCaption).foregroundStyle(palette.textSecondary)

            if preview.requesterHasSoloSpace {
                Toggle("pairing.join.archiveSolo", isOn: $viewModel.acknowledgeSoloArchive)
                    .font(.odCaption)
            }
            Button {
                Task { await viewModel.confirm() }
            } label: {
                if viewModel.isLoading { ProgressView() } else { Text("pairing.join.confirm") }
            }
            .buttonStyle(.odPrimary)
            .disabled(viewModel.isLoading || (preview.requesterHasSoloSpace && !viewModel.acknowledgeSoloArchive))
            Button("common.cancel") { viewModel.reset() }
                .buttonStyle(.odSecondary)
        }
        .odCard()
    }

    private var waiting: some View {
        VStack(spacing: Spacing.md) {
            ProgressView()
            Text("pairing.join.waiting").font(.odBody).foregroundStyle(palette.textPrimary).multilineTextAlignment(.center)
            Button("pairing.join.cancelRequest") { Task { await viewModel.cancelRequest() } }
                .buttonStyle(.odSecondary)
        }
        .frame(maxWidth: .infinity)
        .odCard(padding: Spacing.lg)
    }

    private var approved: some View {
        PairedCelebration()
            .task {
                try? await Task.sleep(for: .seconds(1.8))
                await onPaired()
            }
    }

    private var rejected: some View {
        VStack(spacing: Spacing.md) {
            EmptyStateView(systemImage: "heart.slash", title: "pairing.join.rejected")
            Button("common.retry") { viewModel.reset() }.buttonStyle(.odPrimary)
        }
    }
}

/// "Two avatars move together and a heart appears" (spec §5.2, ~1.8 s; static with Reduce Motion).
struct PairedCelebration: View {
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var together = false

    var body: some View {
        VStack(spacing: Spacing.lg) {
            ZStack {
                HStack(spacing: together ? -16 : 80) {
                    Circle().fill(palette.accent).frame(width: 64, height: 64)
                    Circle().fill(palette.accentSecondary).frame(width: 64, height: 64)
                }
                Image(systemName: "heart.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(palette.action)
                    .scaleEffect(together ? 1 : 0.1)
                    .opacity(together ? 1 : 0)
            }
            .frame(height: 120)
            .accessibilityHidden(true)
            Text("pairing.success").font(.odEmotionalTitle).foregroundStyle(palette.textPrimary)
        }
        .frame(maxWidth: .infinity)
        .onAppear {
            if reduceMotion { together = true } else {
                withAnimation(.spring(response: 1.2, dampingFraction: 0.7)) { together = true }
            }
        }
    }
}

#if DEBUG
#Preview("Choice") {
    SpaceChoiceView(container: .preview) {}
        .environment(SessionStore(auth: InMemoryAuthService(), coupleRepository: AppContainer.preview.coupleRepository))
}
#Preview("Invite") { NavigationStack { CreateInviteView(container: .preview) {} } }
#Preview("Join") { NavigationStack { JoinInviteView(container: .preview) {} } }
#endif
