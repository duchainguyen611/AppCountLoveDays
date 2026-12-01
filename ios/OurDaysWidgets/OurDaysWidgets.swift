import OurDaysCore
import SwiftUI
import WidgetKit

// Home & Lock Screen widgets (spec F08, F09, §8). Data comes from the App Group snapshot written
// by the app; the day count uses the same OurDaysCore convention as Home.

struct CounterEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct CounterProvider: TimelineProvider {
    func placeholder(in context: Context) -> CounterEntry {
        CounterEntry(date: Date(), snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (CounterEntry) -> Void) {
        completion(CounterEntry(date: Date(), snapshot: WidgetSnapshotStore.load() ?? .placeholder))
    }

    /// One entry now and one at each of the next 7 midnights in the couple timezone, so the
    /// number flips at the right moment; iOS may still throttle refreshes.
    func getTimeline(in context: Context, completion: @escaping (Timeline<CounterEntry>) -> Void) {
        let now = Date()
        guard let snapshot = WidgetSnapshotStore.load() else {
            completion(Timeline(entries: [CounterEntry(date: now, snapshot: nil)], policy: .after(now.addingTimeInterval(3600))))
            return
        }
        let dates = [now] + snapshot.dayBoundaries(after: now)
        completion(Timeline(entries: dates.map { CounterEntry(date: $0, snapshot: snapshot) }, policy: .atEnd))
    }
}

extension WidgetSnapshot {
    /// Labelled placeholder for the widget gallery — not real user data.
    static let placeholder = WidgetSnapshot(
        startDate: LocalDate(isoString: "2026-05-30")!, timeZoneIdentifier: TimeZone.current.identifier,
        firstName: "A", secondName: "B", themeID: "ourDays", hideDetails: false, upcomingEvents: []
    )
}

private enum WidgetColors {
    static let rose = Color(red: 0xB4 / 255, green: 0x45 / 255, blue: 0x6E / 255)
    static let ink = Color(red: 0x45 / 255, green: 0x32 / 255, blue: 0x3F / 255)
    static let background = LinearGradient(
        colors: [Color(red: 0xF8 / 255, green: 0xDF / 255, blue: 0xE8 / 255), Color(red: 0xE7 / 255, green: 0xDF / 255, blue: 0xF5 / 255)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
}

struct CounterWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.redactionReasons) private var redaction
    let entry: CounterEntry

    var body: some View {
        Group {
            if let snapshot = entry.snapshot, let days = snapshot.elapsedDays(at: entry.date) {
                content(snapshot, days: days)
            } else {
                Text("widget.empty")
                    .font(.caption)
                    .multilineTextAlignment(.center)
            }
        }
        .widgetURL(URL(string: "ourdays://home"))
        .containerBackground(for: .widget) {
            if family == .systemSmall || family == .systemMedium || family == .systemLarge {
                WidgetColors.background
            } else {
                Color.clear
            }
        }
    }

    @ViewBuilder
    private func content(_ s: WidgetSnapshot, days: Int) -> some View {
        let hide = s.hideDetails || redaction.contains(.privacy)
        switch family {
        case .accessoryCircular:
            VStack(spacing: 0) {
                Image(systemName: "heart.fill").font(.caption2)
                Text(days, format: .number).font(.system(.title3, design: .rounded).weight(.bold)).minimumScaleFactor(0.5)
            }
        case .accessoryInline:
            Label { Text("widget.inline \(days)") } icon: { Image(systemName: "heart.fill") }
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Text(days, format: .number).font(.system(.title2, design: .rounded).weight(.bold))
                Text("home.counter.unit").font(.caption)
            }
        case .systemSmall:
            counter(s, days: days, hide: hide, size: 44)
        case .systemMedium:
            HStack {
                counter(s, days: days, hide: hide, size: 48)
                Divider()
                milestone(s)
            }
        default:
            VStack(alignment: .leading, spacing: 12) {
                counter(s, days: days, hide: hide, size: 60)
                Divider()
                milestone(s)
                if !hide {
                    ForEach(Array(s.upcomingEvents.prefix(3).enumerated()), id: \.offset) { _, event in
                        HStack {
                            Text(verbatim: event.title).lineLimit(1)
                            Spacer()
                            Text(verbatim: String(format: "%02d.%02d", event.date.day, event.date.month))
                        }
                        .font(.caption)
                    }
                }
            }
        }
    }

    private func counter(_ s: WidgetSnapshot, days: Int, hide: Bool, size: CGFloat) -> some View {
        VStack(spacing: 2) {
            if !hide {
                Text(verbatim: [s.firstName, s.secondName].compactMap { $0 }.joined(separator: " ♡ "))
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
            }
            Text(days, format: .number)
                .font(.system(size: size, weight: .bold, design: .rounded).monospacedDigit())
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text("home.counter.unit").font(.caption2)
        }
        .foregroundStyle(WidgetColors.ink)
        .frame(maxWidth: .infinity)
    }

    private func milestone(_ s: WidgetSnapshot) -> some View {
        let next = s.nextMilestone(at: entry.date)
        let n: Int = {
            if case .days(let value) = next.milestone.kind { return value }
            return 0
        }()
        return VStack(alignment: .leading, spacing: 4) {
            Image(systemName: "flag.fill").foregroundStyle(WidgetColors.rose)
            Text("milestone.days \(n)").font(.caption.weight(.semibold))
            Text(next.daysRemaining == 0 ? LocalizedStringKey("countdown.today") : "countdown.daysLeft \(next.daysRemaining)")
                .font(.caption2)
        }
        .foregroundStyle(WidgetColors.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct CounterWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "OurDaysCounter", provider: CounterProvider()) { entry in
            CounterWidgetView(entry: entry)
        }
        .configurationDisplayName("widget.name")
        .description("widget.description")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct OurDaysWidgetBundle: WidgetBundle {
    var body: some Widget {
        CounterWidget()
        CountdownLiveActivity()
    }
}
