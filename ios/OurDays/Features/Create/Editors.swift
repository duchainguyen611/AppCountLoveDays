import PhotosUI
import SwiftUI
import OurDaysCore

/// Shared editor chrome: Save / Cancel, unsaved-changes confirmation, error line (spec §5.5).
private struct EditorChrome<Content: View>: View {
    let titleKey: LocalizedStringKey
    let canSave: Bool
    let hasChanges: Bool
    let isSaving: Bool
    let errorKey: LocalizedStringKey?
    let onSave: () -> Void
    @ViewBuilder let content: () -> Content

    @Environment(\.dismiss) private var dismiss
    @State private var confirmsDiscard = false

    var body: some View {
        Form {
            content()
            if let errorKey {
                Section { Text(errorKey).foregroundStyle(.red) }
            }
        }
        .odScreenBackground()
        .navigationTitle(titleKey)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(hasChanges)
        .interactiveDismissDisabled(hasChanges)
        .toolbar {
            if hasChanges {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { confirmsDiscard = true }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                if isSaving {
                    ProgressView()
                } else {
                    Button("common.save", action: onSave)
                        .disabled(!canSave)
                        .accessibilityIdentifier("editor.save")
                }
            }
        }
        .confirmationDialog("editor.discard.title", isPresented: $confirmsDiscard, titleVisibility: .visible) {
            Button("editor.discard", role: .destructive) { dismiss() }
            Button("editor.keepEditing", role: .cancel) {}
        }
    }
}

private func notifyContentChanged() {
    NotificationCenter.default.post(name: .ourDaysContentChanged, object: nil)
}

/// Bridges LocalDate to DatePicker in the device timezone.
private func dateBinding(_ value: Binding<LocalDate>) -> Binding<Date> {
    Binding(
        get: {
            var c = DateComponents()
            c.year = value.wrappedValue.year
            c.month = value.wrappedValue.month
            c.day = value.wrappedValue.day
            c.hour = 12
            return Calendar.current.date(from: c) ?? Date()
        },
        set: { value.wrappedValue = LocalDate($0, in: .current) }
    )
}

// MARK: Memory / journal

struct MemoryEditorView: View {
    private let repository: MemoryRepository
    private let existing: Memory?
    private let initial: MemoryDraft
    @State private var draft: MemoryDraft
    @State private var isSaving = false
    @State private var errorKey: LocalizedStringKey?
    @Environment(\.dismiss) private var dismiss

    private let mediaRepository: MediaRepository
    @State private var pickedItems: [PhotosPickerItem] = []
    @State private var uploadProgress: Double?

    init(container: AppContainer, editing memory: Memory? = nil, type: MemoryType = .memory) {
        repository = container.memoryRepository
        mediaRepository = container.mediaRepository
        existing = memory
        let today = LocalDate(container.clock.now, in: .current)
        let start = memory.map {
            MemoryDraft(title: $0.title, body: $0.body, occurredOn: $0.occurredOn, mood: $0.mood,
                        locationText: $0.locationText ?? "", type: $0.type, mediaIDs: $0.mediaIDs)
        } ?? MemoryDraft(occurredOn: today, type: type)
        initial = start
        _draft = State(initialValue: start)
    }

    var body: some View {
        EditorChrome(
            titleKey: existing == nil ? (draft.type == .journal ? LocalizedStringKey("create.journal") : LocalizedStringKey("create.memory")) : LocalizedStringKey("editor.edit"),
            canSave: draft.isValid, hasChanges: draft != initial || !pickedItems.isEmpty, isSaving: isSaving, errorKey: errorKey, onSave: save
        ) {
            Section {
                TextField("editor.memory.title", text: $draft.title)
                    .accessibilityIdentifier("editor.title")
                DatePicker("editor.date", selection: dateBinding($draft.occurredOn), displayedComponents: .date)
            }
            Section("editor.memory.body") {
                TextEditor(text: $draft.body).frame(minHeight: 140)
            }
            Section("editor.memory.mood") {
                Picker("editor.memory.mood", selection: $draft.mood) {
                    Text("editor.none").tag(Mood?.none)
                    ForEach(Mood.allCases, id: \.self) { mood in
                        Text(verbatim: mood.emoji).tag(Mood?.some(mood))
                    }
                }
                .pickerStyle(.segmented)
            }
            Section {
                TextField("editor.memory.location", text: $draft.locationText)
            } footer: {
                Text("editor.memory.location.footer")
            }
            Section("media.section") {
                if !draft.mediaIDs.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(draft.mediaIDs, id: \.self) { id in
                                MediaThumbnail(mediaID: id, repository: mediaRepository)
                                    .frame(width: 72, height: 72)
                                    .clipShape(RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
                                    .overlay(alignment: .topTrailing) {
                                        Button { draft.mediaIDs.removeAll { $0 == id } } label: {
                                            Image(systemName: "xmark.circle.fill").symbolRenderingMode(.palette)
                                                .foregroundStyle(.white, .black.opacity(0.6))
                                        }
                                        .accessibilityLabel(Text("media.remove"))
                                    }
                            }
                        }
                    }
                }
                MemoryPhotoPicker(items: $pickedItems, existingCount: draft.mediaIDs.count)
                if let uploadProgress {
                    ProgressView(value: uploadProgress) { Text("media.uploading") }
                }
            }
        }
    }

    /// Uploads newly picked photos first; the memory is saved only after uploads succeed (spec §5.5).
    private func save() {
        isSaving = true
        errorKey = nil
        Task {
            defer {
                isSaving = false
                uploadProgress = nil
            }
            do {
                var final = draft
                let items = pickedItems
                for (index, item) in items.enumerated() {
                    guard let raw = try await item.loadTransferable(type: Data.self) else { throw MediaError.unreadable }
                    let prepared = try ImageCompressor.prepare(raw)
                    let total = Double(items.count)
                    let id = try await mediaRepository.uploadImage(original: prepared.original, thumbnail: prepared.thumbnail) { p in
                        Task { @MainActor in uploadProgress = (Double(index) + p) / total }
                    }
                    final.mediaIDs.append(id)
                    // Keep uploaded ids if a later photo fails, so retry doesn't re-upload them.
                    draft.mediaIDs = final.mediaIDs
                    pickedItems.removeFirst()
                }
                if let existing {
                    _ = try await repository.updateMemory(existing, with: final)
                } else {
                    _ = try await repository.createMemory(final)
                }
                notifyContentChanged()
                dismiss()
            } catch MediaError.tooLarge {
                errorKey = "media.error.tooLarge"
            } catch MediaError.unreadable {
                errorKey = "media.error.unreadable"
            } catch {
                errorKey = error.userMessageKey
            }
        }
    }
}

// MARK: Event

struct EventEditorView: View {
    private let repository: EventRepository
    private let initial: EventDraft
    @State private var draft: EventDraft
    @State private var isSaving = false
    @State private var errorKey: LocalizedStringKey?
    @Environment(\.dismiss) private var dismiss

    init(container: AppContainer) {
        repository = container.eventRepository
        let start = EventDraft(date: LocalDate(container.clock.now, in: .current).adding(days: 7))
        initial = start
        _draft = State(initialValue: start)
    }

    var body: some View {
        EditorChrome(titleKey: "create.event", canSave: draft.isValid, hasChanges: draft != initial, isSaving: isSaving, errorKey: errorKey, onSave: save) {
            Section {
                TextField("editor.event.title", text: $draft.title)
                Picker("editor.event.kind", selection: $draft.kind) {
                    ForEach(EventKind.allCases, id: \.self) { Text($0.titleKey).tag($0) }
                }
                DatePicker("editor.date", selection: dateBinding($draft.date), displayedComponents: .date)
            }
            Section {
                Picker("editor.event.recurrence", selection: $draft.recurrence) {
                    Text("editor.recurrence.none").tag(Recurrence.none)
                    Text("editor.recurrence.monthly").tag(Recurrence.monthly)
                    Text("editor.recurrence.yearly").tag(Recurrence.yearly)
                }
                Picker("editor.event.reminder", selection: $draft.reminder) {
                    Text("editor.reminder.off").tag(ReminderOffset?.none)
                    Text("editor.reminder.sameDay").tag(ReminderOffset?.some(.sameDay))
                    Text("editor.reminder.dayBefore").tag(ReminderOffset?.some(.oneDayBefore))
                    Text("editor.reminder.weekBefore").tag(ReminderOffset?.some(.oneWeekBefore))
                }
            } footer: {
                // Spec §5.6: explain how impossible dates recur.
                if draft.recurrence != .none && draft.date.day > 28 {
                    Text("editor.recurrence.monthEndNote")
                }
            }
            Section("editor.notes") {
                TextEditor(text: $draft.notes).frame(minHeight: 80)
            }
        }
    }

    private func save() {
        isSaving = true
        errorKey = nil
        Task {
            defer { isSaving = false }
            do {
                _ = try await repository.createEvent(draft)
                notifyContentChanged()
                dismiss()
            } catch {
                errorKey = error.userMessageKey
            }
        }
    }
}

// MARK: Goal

struct GoalEditorView: View {
    private let repository: GoalRepository
    private let initial = GoalDraft()
    @State private var draft = GoalDraft()
    @State private var hasDueDate = false
    @State private var dueDate: LocalDate
    @State private var isSaving = false
    @State private var errorKey: LocalizedStringKey?
    @Environment(\.dismiss) private var dismiss

    init(container: AppContainer) {
        repository = container.goalRepository
        _dueDate = State(initialValue: LocalDate(container.clock.now, in: .current).adding(days: 30))
    }

    var body: some View {
        EditorChrome(titleKey: "create.goal", canSave: draft.isValid, hasChanges: draft != initial, isSaving: isSaving, errorKey: errorKey, onSave: save) {
            Section {
                TextField("editor.goal.title", text: $draft.title)
                Picker("editor.goal.category", selection: $draft.category) {
                    ForEach(GoalCategory.allCases, id: \.self) { Label($0.titleKey, systemImage: $0.systemImage).tag($0) }
                }
            }
            Section {
                Toggle("editor.goal.hasDueDate", isOn: $hasDueDate)
                if hasDueDate {
                    DatePicker("editor.goal.dueDate", selection: dateBinding($dueDate), displayedComponents: .date)
                }
            }
            Section("editor.notes") {
                TextEditor(text: $draft.note).frame(minHeight: 80)
            }
        }
    }

    private func save() {
        isSaving = true
        errorKey = nil
        var final = draft
        final.dueDate = hasDueDate ? dueDate : nil
        Task {
            defer { isSaving = false }
            do {
                _ = try await repository.createGoal(final)
                notifyContentChanged()
                dismiss()
            } catch {
                errorKey = error.userMessageKey
            }
        }
    }
}
