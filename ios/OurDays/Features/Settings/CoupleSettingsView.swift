import SwiftUI

/// Pairing management (spec §5.9, §11.3): invite code when solo, unlink when paired, sign out.
struct CoupleSettingsView: View {
    let container: AppContainer
    @Environment(SessionStore.self) private var session
    @Environment(\.palette) private var palette

    @State private var couple: Couple?
    @State private var isLoaded = false
    @State private var confirmsUnlink = false
    @State private var confirmsSignOut = false
    @State private var isWorking = false
    @State private var errorKey: LocalizedStringKey?

    var body: some View {
        Form {
            if let couple {
                Section("settings.couple.info") {
                    LabeledContent("setup.coupleName", value: couple.name)
                    LabeledContent("counter.detail.start", value: couple.relationshipStartDate.displayString)
                    LabeledContent("setup.timezone", value: couple.timeZoneIdentifier)
                }
                Section {
                    if couple.isPaired {
                        Button("settings.couple.unlink", role: .destructive) { confirmsUnlink = true }
                            .disabled(isWorking)
                    } else {
                        NavigationLink("home.invite.cta") {
                            CreateInviteView(container: container) { await session.refreshCouple() }
                        }
                    }
                } footer: {
                    Text(couple.isPaired ? LocalizedStringKey("settings.couple.unlink.footer") : LocalizedStringKey("home.invite.message"))
                }
            } else if isLoaded {
                Section { Text("home.notSetUp.message") }
            }

            if let errorKey {
                Section { Text(errorKey).foregroundStyle(palette.action) }
            }

            Section {
                Button("settings.signOut", role: .destructive) { confirmsSignOut = true }
            }
        }
        .odScreenBackground()
        .navigationTitle("settings.couple")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .confirmationDialog("settings.couple.unlink.confirmTitle", isPresented: $confirmsUnlink, titleVisibility: .visible) {
            Button("settings.couple.unlink", role: .destructive) { Task { await unlink() } }
            Button("common.cancel", role: .cancel) {}
        } message: {
            Text("settings.couple.unlink.confirmMessage")
        }
        .confirmationDialog("settings.signOut", isPresented: $confirmsSignOut, titleVisibility: .visible) {
            Button("settings.signOut", role: .destructive) { Task { await session.signOut() } }
            Button("common.cancel", role: .cancel) {}
        }
    }

    private func load() async {
        couple = try? await container.coupleRepository.activeCouple()
        isLoaded = true
    }

    private func unlink() async {
        isWorking = true
        errorKey = nil
        defer { isWorking = false }
        do {
            try await container.pairingRepository.unlinkCouple()
            await session.refreshCouple()
        } catch {
            errorKey = error.pairingMessageKey
        }
    }
}
