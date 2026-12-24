import ActivityKit
import SwiftUI
import WidgetKit

/// The gap after iron on the Lock Screen and in the Dynamic Island: when it ends, counting down.
struct GapLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: GapAttributes.self) { context in
            let theme = GlanceStore.load()?.theme ?? .ember
            HStack(spacing: 14) {
                Image(systemName: "cup.and.saucer.fill").font(.title2).foregroundStyle(theme.glowColors[0])
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        (context.isStale ? Text("Gap over since") : Text("Gap ends"))
                            .font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.8))
                        Text(context.state.until, style: .time).font(.subheadline.weight(.bold)).foregroundStyle(.white)
                    }
                    ProgressView(timerInterval: context.state.taken...max(context.state.until, context.state.taken.addingTimeInterval(1)),
                                 countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                        .tint(theme.glowColors[1])
                }
                Text(timerInterval: Date()...max(context.state.until, Date().addingTimeInterval(1)), countsDown: true)
                    .font(.system(.title2, design: .rounded).weight(.heavy)).monospacedDigit()
                    .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
                    .frame(width: 92, alignment: .trailing).multilineTextAlignment(.trailing)
                    .opacity(context.isStale ? 0 : 1)
            }
            .padding(16)
            .activityBackgroundTint(Color(hex: theme.colors[0]))
            .activitySystemActionForegroundColor(.white)
            .widgetURL(URL(string: "ferrily://today"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label { Text("Gap ends") } icon: { Image(systemName: "cup.and.saucer.fill") }.font(.subheadline)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.state.until, style: .time).font(.headline)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ProgressView(timerInterval: context.state.taken...max(context.state.until, context.state.taken.addingTimeInterval(1)),
                                 countsDown: true)
                        .tint(.orange)
                }
            } compactLeading: {
                Image(systemName: "cup.and.saucer.fill").foregroundStyle(.orange)
            } compactTrailing: {
                Text(timerInterval: Date()...max(context.state.until, Date().addingTimeInterval(1)), countsDown: true)
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).frame(width: 64).multilineTextAlignment(.trailing)
            } minimal: {
                Image(systemName: "cup.and.saucer.fill").foregroundStyle(.orange)
            }
            .widgetURL(URL(string: "ferrily://today"))
        }
    }
}
