import AppIntents
import SwiftUI
import WidgetKit

struct GapWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "com.ferrily.app.gap", provider: GlanceProvider()) { entry in
            GapWidgetView(entry: entry)
        }
        .configurationDisplayName("Iron and coffee")
        .description("When your gap ends and when your next iron is.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct GapWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: GlanceEntry

    private var text: GlanceText { GlanceText(entry.state, now: entry.date) }

    var body: some View {
        switch family {
        case .systemMedium: medium
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        case .accessoryInline: inline
        default: small
        }
    }

    private var ring: some View {
        let parts = (entry.data ?? GlanceProvider.sample).ring(now: entry.date, calendar: .current)
        return DialRing(arcs: parts.arcs, doses: parts.doses, now: parts.now, theme: entry.theme, width: 10)
    }

    private var answer: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(text.caption).font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.8))
            if let time = text.time {
                Text(time, style: .time).font(.system(.title, design: .rounded).weight(.heavy)).foregroundStyle(.white)
                    .minimumScaleFactor(0.6).lineLimit(1)
            }
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            ring.frame(maxWidth: .infinity, maxHeight: .infinity)
            answer
        }
        .containerBackground(for: .widget) { entry.theme.background }
        .widgetURL(URL(string: "ferrily://today"))
    }

    private var medium: some View {
        HStack(spacing: 16) {
            ring
            VStack(alignment: .leading, spacing: 8) {
                answer
                if text.canTake {
                    Button(intent: TakeIronIntent()) {
                        Text("I took it").font(.subheadline.weight(.bold)).foregroundStyle(Color(hex: entry.theme.colors[0]))
                            .padding(.horizontal, 14).frame(minHeight: 34)
                            .background(.white, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .containerBackground(for: .widget) { entry.theme.background }
        .widgetURL(URL(string: "ferrily://today"))
    }

    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Image(systemName: text.symbol).font(.caption)
                if let time = text.time {
                    Text(time, style: .time).font(.system(size: 12, weight: .bold, design: .rounded)).minimumScaleFactor(0.5).lineLimit(1)
                }
            }
            .padding(4)
        }
        .containerBackground(for: .widget) { Color.clear }
    }

    private var rectangular: some View {
        HStack(spacing: 8) {
            Image(systemName: text.symbol).font(.title3)
            VStack(alignment: .leading, spacing: 0) {
                Text(text.caption).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                if let time = text.time { Text(time, style: .time).font(.subheadline) }
            }
            Spacer(minLength: 0)
        }
        .containerBackground(for: .widget) { Color.clear }
    }

    private var inline: some View {
        HStack(spacing: 4) {
            Image(systemName: text.symbol)
            if let time = text.time { Text(text.caption) + Text(verbatim: " ") + Text(time, style: .time) } else { Text(text.caption) }
        }
        .containerBackground(for: .widget) { Color.clear }
    }
}
