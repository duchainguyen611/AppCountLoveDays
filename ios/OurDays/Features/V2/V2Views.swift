import OurDaysCore
import SwiftUI

// V2 emotional features (spec §7, Phase 6–7). Gentle by design: no pressure, no guilt.

/// Entry card on the Us tab.
struct MoreTogetherSection: View {
    let container: AppContainer
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("v2.section").font(.odCardTitle).foregroundStyle(palette.textPrimary).accessibilityAddTraits(.isHeader)
            link("envelope.fill", "v2.loveJar") { LoveJarView(container: container) }
            link("questionmark.bubble.fill", "v2.question") { DailyQuestionView(container: container) }
            link("flame.fill", "v2.streak") { StreakView(container: container) }
            link("rosette", "v2.rewards") { RewardsView(container: container) }
            link("sparkles.rectangle.stack.fill", "v2.year") { YearTogetherView(container: container) }
        }
        .odCard()
    }

    private func link<D: View>(_ icon: String, _ title: LocalizedStringKey, @ViewBuilder destination: @escaping () -> D) -> some View {
        NavigationLink(destination: destination) {
            HStack {
                SettingsRow(systemImage: icon, title: title)
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(palette.textSecondary)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: Love Jar

struct LoveJarView: View {
    let container: AppContainer
    @Environment(\.palette) private var palette
    @State private var letters: [LoveLetter] = []
    @State private var opened: String?
    @State private var isWriting = false
    @State private var errorKey: LocalizedStringKey?

    var body: some View {
        List {
            Section {
                VStack(spacing: Spacing.sm) {
                    Image(systemName: "heart.text.square.fill")
                        .font(.system(size: 64))
                        .foregroundStyle(palette.heroGradient)
                        .accessibilityHidden(true)
                    Text("v2.loveJar.count \(letters.filter { !$0.isMine && !$0.isOpened }.count)")
                        .font(.odBody).foregroundStyle(palette.textSecondary)
                    Button("v2.loveJar.drawRandom") { Task { await drawRandom() } }
                        .buttonStyle(.odPrimary)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
            Section("v2.loveJar.toMe") {
                ForEach(letters.filter { !$0.isMine }) { letter in
                    letterRow(letter)
                }
            }
            Section("v2.loveJar.fromMe") {
                ForEach(letters.filter(\.isMine)) { letter in
                    letterRow(letter)
                }
            }
            if let errorKey { Section { Text(errorKey).foregroundStyle(palette.action) } }
        }
        .odScreenBackground()
        .navigationTitle("v2.loveJar")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { isWriting = true } label: { Image(systemName: "square.and.pencil") }
                    .accessibilityLabel(Text("v2.loveJar.write"))
            }
        }
        .task { await load() }
        .sheet(isPresented: $isWriting) { NavigationStack { WriteLetterView(container: container) { await load() } } }
        .sheet(item: Binding(get: { opened.map(OpenedLetter.init) }, set: { opened = $0?.body })) { letter in
            OpenedLetterView(text: letter.body)
        }
    }

    private func letterRow(_ letter: LoveLetter) -> some View {
        HStack {
            Image(systemName: letter.isOpened ? "envelope.open.fill" : "envelope.fill").foregroundStyle(palette.action)
            VStack(alignment: .leading) {
                if let body = letter.body {
                    Text(verbatim: body).lineLimit(2)
                } else if let date = letter.openOn {
                    Text("v2.loveJar.opensOn \(date.displayString)")
                } else {
                    Text("v2.loveJar.sealed")
                }
            }
            Spacer()
            if !letter.isMine && !letter.isOpened && (letter.openOn.map { $0 <= LocalDate(container.clock.now, in: .current) } ?? true) {
                Button("v2.loveJar.open") { Task { await open(letter) } }
            }
        }
    }

    private func load() async {
        do { letters = try await container.v2Repository.letters() } catch { errorKey = error.userMessageKey }
    }

    private func open(_ letter: LoveLetter) async {
        do {
            opened = try await container.v2Repository.openLetter(id: letter.id)
            await load()
        } catch { errorKey = error.userMessageKey }
    }

    private func drawRandom() async {
        do {
            if let body = try await container.v2Repository.openRandomLetter() {
                opened = body
                await load()
            } else {
                errorKey = "v2.loveJar.empty"
            }
        } catch { errorKey = error.userMessageKey }
    }
}

private struct OpenedLetter: Identifiable {
    let body: String
    var id: String { body }
}

/// Envelope-opening reveal (spec §9: 1.5 s; static with Reduce Motion).
private struct OpenedLetterView: View {
    let text: String
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = false

    var body: some View {
        VStack(spacing: Spacing.lg) {
            Image(systemName: revealed ? "envelope.open.fill" : "envelope.fill")
                .font(.system(size: 72))
                .foregroundStyle(palette.action)
                .contentTransition(.symbolEffect(.replace))
            Text(verbatim: text)
                .font(.system(.title3, design: .serif))
                .foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.center)
                .opacity(revealed ? 1 : 0)
                .offset(y: revealed ? 0 : 20)
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.blush.ignoresSafeArea())
        .presentationDetents([.medium])
        .onAppear {
            if reduceMotion { revealed = true } else { withAnimation(.easeOut(duration: 1.5)) { revealed = true } }
        }
    }
}

private struct WriteLetterView: View {
    let container: AppContainer
    let onDone: () async -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var byDate = false
    @State private var openOn = Date().addingTimeInterval(7 * 86_400)
    @State private var errorKey: LocalizedStringKey?

    var body: some View {
        Form {
            Section("v2.loveJar.letter") { TextEditor(text: $text).frame(minHeight: 160) }
            Section {
                Toggle("v2.loveJar.byDate", isOn: $byDate)
                if byDate {
                    DatePicker("v2.loveJar.openDate", selection: $openOn, in: Date().addingTimeInterval(86_400)..., displayedComponents: .date)
                }
            } footer: { Text("v2.loveJar.footer") }
            if let errorKey { Section { Text(errorKey).foregroundStyle(.red) } }
        }
        .navigationTitle("v2.loveJar.write")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("common.cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("common.save") {
                    Task {
                        do {
                            try await container.v2Repository.writeLetter(body: text, openOn: byDate ? LocalDate(openOn, in: .current) : nil)
                            await onDone()
                            dismiss()
                        } catch { errorKey = error.userMessageKey }
                    }
                }
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || text.count > 5000)
            }
        }
    }
}

// MARK: Daily Question

struct DailyQuestionView: View {
    let container: AppContainer
    @Environment(\.palette) private var palette
    @State private var question: DailyQuestion?
    @State private var answer = ""
    @State private var errorKey: LocalizedStringKey?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                if let q = question {
                    Text(verbatim: q.text).font(.odEmotionalTitle).foregroundStyle(palette.textPrimary)
                    if q.revealed {
                        answerCard("v2.question.you", q.myAnswer ?? "")
                        answerCard("v2.question.partner", q.partnerAnswer ?? "")
                    } else if q.answeredByMe {
                        Text(q.answeredByPartner ? LocalizedStringKey("v2.question.revealing") : LocalizedStringKey("v2.question.waiting"))
                            .font(.odBody).foregroundStyle(palette.textSecondary).odCard()
                    } else {
                        TextEditor(text: $answer).frame(minHeight: 140).odCard(padding: Spacing.xs)
                        Text(q.answeredByPartner ? LocalizedStringKey("v2.question.partnerDone") : LocalizedStringKey("v2.question.private"))
                            .font(.odCaption).foregroundStyle(palette.textSecondary)
                        Button("v2.question.submit") { Task { await submit(q) } }
                            .buttonStyle(.odPrimary)
                            .disabled(answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    Text("v2.question.skipNote").font(.odCaption).foregroundStyle(palette.textSecondary)
                } else {
                    LoadingSkeleton(height: 200)
                }
                if let errorKey { Text(errorKey).foregroundStyle(palette.action) }
            }
            .padding(Spacing.screen)
        }
        .odScreenBackground()
        .navigationTitle("v2.question")
        .task { await load() }
    }

    private func answerCard(_ title: LocalizedStringKey, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(title).font(.odCaption).foregroundStyle(palette.textSecondary)
            Text(verbatim: text).font(.odBody).foregroundStyle(palette.textPrimary)
        }
        .odCard()
    }

    private func load() async {
        do { question = try await container.v2Repository.todayQuestion() } catch { errorKey = error.userMessageKey }
    }

    private func submit(_ q: DailyQuestion) async {
        do {
            try await container.v2Repository.submitAnswer(dateKey: q.dateKey, text: answer)
            await load()
        } catch { errorKey = error.userMessageKey }
    }
}

// MARK: Streak

struct StreakView: View {
    let container: AppContainer
    @Environment(\.palette) private var palette
    @State private var info: StreakInfo?
    @State private var errorKey: LocalizedStringKey?

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.md) {
                if let info {
                    HStack {
                        stat("v2.streak.current", info.current)
                        stat("v2.streak.longest", info.longest)
                    }
                    HStack(spacing: Spacing.xs) {
                        ForEach(info.week, id: \.date) { day in
                            VStack(spacing: 4) {
                                Image(systemName: day.me && day.partner ? "heart.fill" : (day.me || day.partner ? "heart.lefthalf.filled" : "heart"))
                                    .foregroundStyle(palette.action)
                                Text(verbatim: String(day.date.suffix(2))).font(.caption2).foregroundStyle(palette.textSecondary)
                            }
                            .frame(maxWidth: .infinity)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(Text(verbatim: day.date))
                            .accessibilityValue(Text(day.me && day.partner ? LocalizedStringKey("v2.streak.both") : LocalizedStringKey("v2.streak.notBoth")))
                        }
                    }
                    .odCard()
                }
                Button("v2.streak.checkIn") { Task { await checkIn() } }.buttonStyle(.odPrimary)
                Text("v2.streak.note").font(.odCaption).foregroundStyle(palette.textSecondary).multilineTextAlignment(.center)
                if let errorKey { Text(errorKey).foregroundStyle(palette.action) }
            }
            .padding(Spacing.screen)
        }
        .odScreenBackground()
        .navigationTitle("v2.streak")
        .task {
            do { info = try await container.v2Repository.streak() } catch { errorKey = error.userMessageKey }
        }
    }

    private func stat(_ title: LocalizedStringKey, _ value: Int) -> some View {
        VStack {
            Text(value, format: .number).font(.odCounter(size: 44)).foregroundStyle(palette.textPrimary)
            Text(title).font(.odCaption).foregroundStyle(palette.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .odCard()
    }

    private func checkIn() async {
        do { info = try await container.v2Repository.checkIn() } catch { errorKey = error.userMessageKey }
    }
}

// MARK: Rewards

struct RewardsView: View {
    let container: AppContainer
    @Environment(\.palette) private var palette
    @State private var statuses: [BadgeStatus] = []

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Spacing.sm)], spacing: Spacing.sm) {
                ForEach(statuses, id: \.badge) { s in
                    VStack(spacing: Spacing.xs) {
                        Image(systemName: s.isUnlocked ? "rosette" : "lock.fill")
                            .font(.system(size: 40))
                            .foregroundStyle(s.isUnlocked ? palette.action : palette.textSecondary)
                        Text(s.badge.titleKey).font(.odCardTitle).foregroundStyle(palette.textPrimary)
                        Text(s.isUnlocked ? LocalizedStringKey("v2.rewards.unlocked \(s.unlockDate.displayString)") : "v2.rewards.remaining \(s.daysRemaining)")
                            .font(.odCaption).foregroundStyle(palette.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .odCard()
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(Spacing.screen)
        }
        .odScreenBackground()
        .navigationTitle("v2.rewards")
        .task {
            if let couple = try? await container.coupleRepository.activeCouple() {
                statuses = RewardCatalog.statuses(startDate: couple.relationshipStartDate, today: LocalDate(container.clock.now, in: couple.timeZone))
            }
        }
    }
}

extension Badge {
    var titleKey: LocalizedStringKey {
        switch self {
        case .firstStep: "badge.firstStep"
        case .sweetMonth: "badge.sweetMonth"
        case .loveBloom: "badge.loveBloom"
        case .together: "badge.together"
        case .firstYear: "badge.firstYear"
        case .timeless: "badge.timeless"
        }
    }
}

// MARK: Year Together

struct YearTogetherView: View {
    let container: AppContainer
    @Environment(\.palette) private var palette
    @State private var summary: YearSummary?
    @State private var page = 0

    var body: some View {
        Group {
            if let s = summary {
                TabView(selection: $page) {
                    story("calendar", "v2.year.days \(s.daysTogetherThisYear)").tag(0)
                    story("photo.stack", "v2.year.memories \(s.memories) \(s.photos)").tag(1)
                    story("target", "v2.year.goals \(s.goalsCompleted)").tag(2)
                    story("mappin.and.ellipse", s.places.isEmpty ? LocalizedStringKey("v2.year.noPlaces") : "v2.year.places \(s.places.prefix(3).joined(separator: ", "))").tag(3)
                    if let month = s.busiestMonth { story("star.fill", "v2.year.busiest \(month)").tag(4) }
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
            } else {
                ProgressView()
            }
        }
        .background(palette.heroGradient.ignoresSafeArea())
        .navigationTitle("v2.year")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func story(_ icon: String, _ text: LocalizedStringKey) -> some View {
        VStack(spacing: Spacing.lg) {
            Image(systemName: icon).font(.system(size: 56)).foregroundStyle(palette.action).accessibilityHidden(true)
            Text(text).font(.odEmotionalTitle).foregroundStyle(palette.textPrimary).multilineTextAlignment(.center)
        }
        .padding(Spacing.xl)
    }

    /// Real data only; nothing is exported or posted automatically (spec §7).
    private func load() async {
        guard let couple = try? await container.coupleRepository.activeCouple() else { return }
        let today = LocalDate(container.clock.now, in: couple.timeZone)
        let memories = (try? await container.memoryRepository.memories()) ?? []
        let goals = (try? await container.goalRepository.goals()) ?? []
        summary = YearTogether.summary(
            year: today.year,
            startDate: couple.relationshipStartDate,
            today: today,
            memories: memories.map { YearItem(date: $0.occurredOn, mediaCount: $0.mediaCount, place: $0.locationText) },
            goalsCompletedOn: goals.compactMap { $0.completedAt.map { LocalDate($0, in: couple.timeZone) } }
        )
    }
}

// MARK: Special Mode

/// Home banner on anniversaries, birthdays, Valentine's and Christmas (spec §7). Can be turned off.
struct SpecialOccasionBanner: View {
    let occasion: SpecialOccasion
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: icon).font(.title2).foregroundStyle(palette.onAction).accessibilityHidden(true)
            Text(title).font(.odCardTitle).foregroundStyle(palette.onAction)
            Spacer()
        }
        .padding(Spacing.md)
        .background(palette.action, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var icon: String {
        switch occasion {
        case .anniversary: "heart.circle.fill"
        case .birthday: "gift.fill"
        case .valentine: "heart.fill"
        case .christmas: "snowflake"
        }
    }

    private var title: LocalizedStringKey {
        switch occasion {
        case .anniversary(let years): "special.anniversary \(years)"
        case .birthday(let name): "special.birthday \(name)"
        case .valentine: "special.valentine"
        case .christmas: "special.christmas"
        }
    }
}
