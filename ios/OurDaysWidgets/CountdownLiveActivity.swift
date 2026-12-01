import ActivityKit
import SwiftUI
import WidgetKit

struct CountdownLiveActivity: Widget {
    private let rose = Color(red: 0xB4 / 255, green: 0x45 / 255, blue: 0x6E / 255)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CountdownActivityAttributes.self) { context in
            // Lock Screen / banner
            HStack {
                Image(systemName: "heart.fill").foregroundStyle(rose)
                VStack(alignment: .leading) {
                    Text(verbatim: context.attributes.title).font(.headline).lineLimit(1)
                    Text(timerInterval: Date()...max(Date(), context.state.target), countsDown: true)
                        .font(.title2.monospacedDigit().weight(.semibold))
                }
                Spacer()
            }
            .padding()
            .activityBackgroundTint(Color(red: 0xF8 / 255, green: 0xDF / 255, blue: 0xE8 / 255))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "heart.fill").foregroundStyle(rose)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(verbatim: context.attributes.title).font(.headline).lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(timerInterval: Date()...max(Date(), context.state.target), countsDown: true)
                        .font(.title.monospacedDigit().weight(.bold))
                }
            } compactLeading: {
                Image(systemName: "heart.fill").foregroundStyle(rose)
            } compactTrailing: {
                Text(timerInterval: Date()...max(Date(), context.state.target), countsDown: true)
                    .monospacedDigit()
                    .frame(maxWidth: 56)
            } minimal: {
                Image(systemName: "heart.fill").foregroundStyle(rose)
            }
        }
    }
}
