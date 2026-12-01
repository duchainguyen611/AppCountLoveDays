import SwiftUI
import OurDaysCore

/// Memories hub (spec §5.4, §5.6): Timeline / Album / Calendar.
struct MemoriesView: View {
    enum Segment: String, CaseIterable, Identifiable {
        case timeline, album, calendar
        var id: String { rawValue }
        var titleKey: LocalizedStringKey {
            switch self {
            case .timeline: "memories.segment.timeline"
            case .album: "memories.segment.album"
            case .calendar: "memories.segment.calendar"
            }
        }
    }

    @Environment(\.palette) private var palette
    @State private var viewModel: MemoriesViewModel
    @State private var segment: Segment = .timeline
    private let today: LocalDate
    private let container: AppContainer

    init(container: AppContainer) {
        self.container = container
        _viewModel = State(initialValue: MemoriesViewModel(container: container))
        today = LocalDate(container.clock.now, in: .current)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    Picker("memories.segment.label", selection: $segment) {
                        ForEach(Segment.allCases) { Text($0.titleKey).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    switch viewModel.state {
                    case .idle, .loading:
                        ForEach(0..<3, id: \.self) { _ in LoadingSkeleton(height: 200) }
                    case .empty:
                        EmptyStateView(systemImage: "sparkles", title: "memories.empty.title", message: "memories.empty.message")
                    case .error(let message):
                        ErrorStateView(message: message) { Task { await viewModel.load() } }
                    case .content(let content):
                        switch segment {
                        case .timeline: TimelineSection(groups: content.groups, container: container)
                        case .album: AlbumSection(memories: content.memories, mediaRepository: container.mediaRepository)
                        case .calendar: CalendarSection(viewModel: viewModel, today: today)
                        }
                    }
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, Spacing.lg)
            }
            .odScreenBackground()
            .navigationTitle("tab.memories")
            .task { await viewModel.load() }
            .onReceive(NotificationCenter.default.publisher(for: .ourDaysContentChanged)) { _ in
                Task { await viewModel.load() }
            }
            .refreshable { await viewModel.load() }
        }
    }
}

private struct TimelineSection: View {
    @Environment(\.palette) private var palette
    let groups: [MemoriesViewModel.MonthGroup]
    let container: AppContainer

    var body: some View {
        if groups.isEmpty {
            EmptyStateView(systemImage: "sparkles", title: "memories.empty.title", message: "memories.empty.message")
        } else {
            LazyVStack(alignment: .leading, spacing: Spacing.md) {
                ForEach(groups) { group in
                    Text("memories.month \(group.month) \(String(group.year))")
                        .font(.odCardTitle)
                        .foregroundStyle(palette.textSecondary)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(group.memories) { memory in
                        NavigationLink {
                            MemoryDetailView(memory: memory, container: container)
                        } label: {
                            MemoryCard(memory: memory, mediaRepository: container.mediaRepository)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

/// Album grid — placeholders until media upload/thumbnails land in Phase 3.
private struct MediaSelection: Identifiable {
    let id: String
}

private struct AlbumSection: View {
    @Environment(\.palette) private var palette
    let memories: [Memory]
    let mediaRepository: MediaRepository
    @State private var viewerSelection: String?
    private let columns = [GridItem(.adaptive(minimum: 100), spacing: Spacing.xs)]

    var body: some View {
        let mediaIDs = memories.flatMap(\.mediaIDs)
        // Sample data (Debug) has counts but no uploaded files.
        let withMedia = memories.filter { $0.mediaCount > 0 && $0.mediaIDs.isEmpty }
        if mediaIDs.isEmpty && withMedia.isEmpty {
            EmptyStateView(systemImage: "photo.on.rectangle", title: "album.empty.title")
        } else if !mediaIDs.isEmpty {
            LazyVGrid(columns: columns, spacing: Spacing.xs) {
                ForEach(mediaIDs, id: \.self) { id in
                    Button { viewerSelection = id } label: {
                        MediaThumbnail(mediaID: id, repository: mediaRepository)
                            .aspectRatio(1, contentMode: .fill)
                            .clipShape(RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .fullScreenCover(item: Binding(get: { viewerSelection.map(MediaSelection.init) }, set: { viewerSelection = $0?.id })) { selection in
                MediaViewer(mediaIDs: mediaIDs, selection: selection.id, repository: mediaRepository)
            }
        } else {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text("album.placeholderNotice")
                    .font(.odCaption)
                    .foregroundStyle(palette.textSecondary)
                LazyVGrid(columns: columns, spacing: Spacing.xs) {
                    ForEach(withMedia) { memory in
                        RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
                            .fill(palette.heroGradient)
                            .aspectRatio(1, contentMode: .fit)
                            .overlay(alignment: .bottomLeading) {
                                Text(verbatim: memory.title)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(palette.textPrimary)
                                    .lineLimit(2)
                                    .padding(Spacing.xs)
                            }
                            .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
}

private struct CalendarSection: View {
    @Environment(\.palette) private var palette
    @Bindable var viewModel: MemoriesViewModel
    let today: LocalDate

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
    private let weekdayKeys: [LocalizedStringKey] = [
        "calendar.weekday.mon", "calendar.weekday.tue", "calendar.weekday.wed", "calendar.weekday.thu",
        "calendar.weekday.fri", "calendar.weekday.sat", "calendar.weekday.sun",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            VStack(spacing: Spacing.sm) {
                HStack {
                    Button { viewModel.moveMonth(by: -1) } label: {
                        Image(systemName: "chevron.left").frame(width: Metrics.minTouch, height: Metrics.minTouch)
                    }
                    .accessibilityLabel(Text("calendar.previousMonth"))
                    Spacer()
                    Text("memories.month \(viewModel.displayedMonth.month) \(String(viewModel.displayedMonth.year))")
                        .font(.odCardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Button { viewModel.moveMonth(by: 1) } label: {
                        Image(systemName: "chevron.right").frame(width: Metrics.minTouch, height: Metrics.minTouch)
                    }
                    .accessibilityLabel(Text("calendar.nextMonth"))
                }
                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(weekdayKeys.indices, id: \.self) { i in
                        Text(weekdayKeys[i])
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.textSecondary)
                    }
                    ForEach(Array(viewModel.monthGrid.enumerated()), id: \.offset) { _, date in
                        if let date {
                            dayCell(date)
                        } else {
                            Color.clear.frame(height: Metrics.minTouch)
                        }
                    }
                }
                Button("calendar.today") { viewModel.goToToday(today) }
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: Metrics.minTouch)
            }
            .odCard()

            selectedDayList
        }
    }

    private func dayCell(_ date: LocalDate) -> some View {
        let isSelected = date == viewModel.selectedDate
        let isToday = date == today
        let hasItems = viewModel.hasItems(on: date)
        return Button {
            viewModel.selectedDate = date
        } label: {
            VStack(spacing: 2) {
                Text(date.day, format: .number)
                    .font(.callout.weight(isToday ? .bold : .regular))
                    .foregroundStyle(isSelected ? palette.onAction : palette.textPrimary)
                // Marker uses a symbol, not color alone (spec §3.1).
                Image(systemName: "heart.fill")
                    .font(.system(size: 6))
                    .foregroundStyle(isSelected ? palette.onAction : palette.action)
                    .opacity(hasItems ? 1 : 0)
            }
            .frame(maxWidth: .infinity, minHeight: Metrics.minTouch)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isSelected ? palette.action : (isToday ? palette.blush : .clear))
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(date.displayString))
        .accessibilityValue(Text(hasItems ? LocalizedStringKey("calendar.hasItems") : ""))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var selectedDayList: some View {
        let events = viewModel.events(on: viewModel.selectedDate)
        let memories = viewModel.memories(on: viewModel.selectedDate)
        Text(viewModel.selectedDate.displayString)
            .font(.odCardTitle)
            .foregroundStyle(palette.textPrimary)
        if events.isEmpty && memories.isEmpty {
            Text("calendar.nothing")
                .font(.odBody)
                .foregroundStyle(palette.textSecondary)
        }
        ForEach(events) { event in
            HStack(spacing: Spacing.sm) {
                Image(systemName: event.kind.systemImage).foregroundStyle(palette.action)
                VStack(alignment: .leading) {
                    Text(verbatim: event.title).foregroundStyle(palette.textPrimary)
                    Text(event.kind.titleKey).font(.caption).foregroundStyle(palette.textSecondary)
                }
            }
            .odCard(padding: Spacing.sm)
            .accessibilityElement(children: .combine)
        }
        ForEach(memories) { MemoryCard(memory: $0) }
    }
}

struct MemoryDetailView: View {
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    let memory: Memory
    let container: AppContainer
    @State private var currentUserID: String?
    @State private var isEditing = false
    @State private var confirmsDelete = false
    @State private var errorKey: LocalizedStringKey?

    /// V1: only the author edits or deletes (spec §5.4; enforced by Rules too).
    private var isAuthor: Bool { currentUserID == memory.authorID }

    var body: some View {
        content
            .task { currentUserID = try? await container.coupleRepository.currentUser().id }
            .toolbar {
                if isAuthor {
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            Button("editor.edit", systemImage: "pencil") { isEditing = true }
                            Button("editor.delete", systemImage: "trash", role: .destructive) { confirmsDelete = true }
                        } label: {
                            Image(systemName: "ellipsis.circle").accessibilityLabel(Text("editor.more"))
                        }
                    }
                }
            }
            .sheet(isPresented: $isEditing) {
                NavigationStack { MemoryEditorView(container: container, editing: memory) }
            }
            .confirmationDialog("editor.delete.confirm", isPresented: $confirmsDelete, titleVisibility: .visible) {
                Button("editor.delete", role: .destructive) {
                    Task {
                        do {
                            try await container.memoryRepository.deleteMemory(id: memory.id)
                            NotificationCenter.default.post(name: .ourDaysContentChanged, object: nil)
                            dismiss()
                        } catch {
                            errorKey = error.userMessageKey
                        }
                    }
                }
                Button("common.cancel", role: .cancel) {}
            }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .fill(palette.heroGradient)
                    .frame(height: 240)
                    .accessibilityHidden(true)
                HStack {
                    Text(memory.occurredOn.displayString)
                    if let mood = memory.mood {
                        Text(verbatim: "· \(mood.emoji)")
                        Text(mood.titleKey)
                    }
                }
                .font(.odCaption)
                .foregroundStyle(palette.textSecondary)
                Text(verbatim: memory.title)
                    .font(.odEmotionalTitle)
                    .foregroundStyle(palette.textPrimary)
                if let place = memory.locationText {
                    Label { Text(verbatim: place) } icon: { Image(systemName: "mappin.and.ellipse") }
                        .font(.subheadline)
                        .foregroundStyle(palette.textSecondary)
                }
                Text(verbatim: memory.body)
                    .font(.odBody)
                    .foregroundStyle(palette.textPrimary)
                if let errorKey {
                    Text(errorKey).font(.odCaption).foregroundStyle(palette.action)
                }
            }
            .padding(Spacing.screen)
        }
        .odScreenBackground()
        .navigationBarTitleDisplayMode(.inline)
    }
}

#if DEBUG
#Preview {
    MemoriesView(container: .preview)
}
#endif
