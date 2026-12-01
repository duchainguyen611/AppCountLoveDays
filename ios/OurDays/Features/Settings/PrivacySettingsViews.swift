import OurDaysCore
import SwiftUI

/// Face ID lock + widget privacy (spec §5.9 "Bảo mật").
struct SecuritySettingsView: View {
    @Environment(AppLock.self) private var lock
    @State private var hideWidgetDetails = WidgetSync.hidesDetails

    var body: some View {
        Form {
            Section {
                Toggle("security.lock.toggle", isOn: Binding(
                    get: { lock.isEnabled },
                    set: { value in Task { await lock.setEnabled(value) } }
                ))
                if let error = lock.lastErrorKey {
                    Text(error).font(.odCaption).foregroundStyle(.secondary)
                }
            } footer: {
                Text("security.lock.footer")
            }
            Section {
                Toggle("security.widget.hide", isOn: $hideWidgetDetails)
                    .onChange(of: hideWidgetDetails) { _, value in WidgetSync.hidesDetails = value }
            } footer: {
                Text("security.widget.footer")
            }
            Section {
                Text("settings.privacyPromise").font(.odCaption).foregroundStyle(.secondary)
            }
        }
        .odScreenBackground()
        .navigationTitle("settings.security")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// How to add widgets (spec §5.9 "Widget"); the widget itself lives in the extension.
struct WidgetSettingsView: View {
    var body: some View {
        Form {
            Section("widget.howTo.title") {
                Label("widget.howTo.step1", systemImage: "1.circle")
                Label("widget.howTo.step2", systemImage: "2.circle")
                Label("widget.howTo.step3", systemImage: "3.circle")
            }
            Section {
                Text("widget.howTo.lockScreen")
            }
        }
        .odScreenBackground()
        .navigationTitle("settings.widget")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Export and account deletion (spec §5.9 "Dữ liệu", §13).
struct DataSettingsView: View {
    let container: AppContainer
    @Environment(SessionStore.self) private var session
    @State private var exportURL: URL?
    @State private var isExporting = false
    @State private var confirmsDelete = false
    @State private var isDeleting = false
    @State private var errorKey: LocalizedStringKey?

    var body: some View {
        Form {
            Section {
                if let exportURL {
                    ShareLink(item: exportURL) { Label("data.export.share", systemImage: "square.and.arrow.up") }
                } else {
                    Button {
                        Task { await export() }
                    } label: {
                        if isExporting { ProgressView() } else { Label("data.export", systemImage: "doc.text") }
                    }
                }
            } footer: {
                Text("data.export.footer")
            }
            Section {
                Button("data.deleteAccount", role: .destructive) { confirmsDelete = true }
                    .disabled(isDeleting)
            } footer: {
                Text("data.deleteAccount.footer")
            }
            if let errorKey {
                Section { Text(errorKey).foregroundStyle(.red) }
            }
        }
        .odScreenBackground()
        .navigationTitle("settings.data")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("data.deleteAccount.confirmTitle", isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button("data.deleteAccount", role: .destructive) { Task { await deleteAccount() } }
            Button("common.cancel", role: .cancel) {}
        } message: {
            Text("data.deleteAccount.confirmMessage")
        }
        // Temporary export files are removed after use (spec §13).
        .onDisappear { removeExport() }
    }

    private func export() async {
        isExporting = true
        errorKey = nil
        defer { isExporting = false }
        do {
            let data = try await DataExporter.export(container: container)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("OurDays-export.json")
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            exportURL = url
        } catch {
            errorKey = error.userMessageKey
        }
    }

    private func removeExport() {
        if let exportURL { try? FileManager.default.removeItem(at: exportURL) }
        exportURL = nil
    }

    private func deleteAccount() async {
        isDeleting = true
        defer { isDeleting = false }
        do {
            removeExport()
            try await session.deleteAccount()
        } catch {
            errorKey = error.pairingMessageKey
        }
    }
}

/// JSON export of what this user can read (no media binaries; ids reference Storage files).
enum DataExporter {
    struct Export: Encodable {
        let exportedAt: Date
        let user: UserRecord
        let couple: CoupleRecord?
        let memories: [MemoryRecord]
        let events: [EventRecord]
        let goals: [GoalRecord]
    }
    struct UserRecord: Encodable { let id: String; let displayName: String }
    struct CoupleRecord: Encodable { let name: String; let relationshipStartDate: String; let timezone: String; let memberIds: [String] }
    struct MemoryRecord: Encodable { let id, authorId, title, body, occurredOn, type: String; let mood: String?; let locationText: String?; let mediaIds: [String] }
    struct EventRecord: Encodable { let id, authorId, title, kind, date, recurrence, notes: String; let reminderDaysBefore: Int? }
    struct GoalRecord: Encodable { let id, authorId, title, note, category: String; let dueDate: String?; let isDone: Bool }

    @MainActor
    static func export(container: AppContainer) async throws -> Data {
        let me = try await container.coupleRepository.currentUser()
        let couple = try await container.coupleRepository.activeCouple()
        let memories = (try? await container.memoryRepository.memories()) ?? []
        let events = (try? await container.eventRepository.events()) ?? []
        let goals = (try? await container.goalRepository.goals()) ?? []
        let payload = Export(
            exportedAt: container.clock.now,
            user: UserRecord(id: me.id, displayName: me.displayName),
            couple: couple.map { CoupleRecord(name: $0.name, relationshipStartDate: $0.relationshipStartDate.isoString, timezone: $0.timeZoneIdentifier, memberIds: $0.memberIDs) },
            memories: memories.map { MemoryRecord(id: $0.id, authorId: $0.authorID, title: $0.title, body: $0.body, occurredOn: $0.occurredOn.isoString, type: $0.type.rawValue, mood: $0.mood?.rawValue, locationText: $0.locationText, mediaIds: $0.mediaIDs) },
            events: events.map { EventRecord(id: $0.id, authorId: $0.authorID, title: $0.title, kind: $0.kind.rawValue, date: $0.date.isoString, recurrence: $0.recurrence.rawValue, notes: $0.notes, reminderDaysBefore: $0.reminder?.rawValue) },
            goals: goals.map { GoalRecord(id: $0.id, authorId: $0.authorID, title: $0.title, note: $0.note, category: $0.category.rawValue, dueDate: $0.dueDate?.isoString, isDone: $0.isDone) }
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(payload)
    }
}
