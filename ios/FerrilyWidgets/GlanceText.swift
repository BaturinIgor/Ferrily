import SwiftUI
import WidgetKit

/// The words for one state, shared by every widget size and the Lock Screen.
struct GlanceText {
    let caption: LocalizedStringKey
    /// A clock time under the caption, when there is one.
    let time: Date?
    let symbol: String
    /// Whether "I took it" makes sense now.
    let canTake: Bool

    init(_ state: GlanceState?) {
        switch state {
        case .window(_, let until):
            (caption, time, symbol, canTake) = ("Gap ends", until, "cup.and.saucer.fill", false)
        case .blocked(let until):
            (caption, time, symbol, canTake) = ("Iron from", until, "hourglass", true)
        case .takeNow:
            (caption, time, symbol, canTake) = ("Time for iron", nil, "pills.fill", true)
        case .next(let date):
            (caption, time, symbol, canTake) = ("Next iron", date, "clock", false)
        case .nothingPlanned:
            (caption, time, symbol, canTake) = ("No iron today", nil, "moon.zzz.fill", false)
        case nil:
            (caption, time, symbol, canTake) = ("Open Ferrily to set up", nil, "circle.dashed", false)
        }
    }
}

struct GlanceEntry: TimelineEntry {
    let date: Date
    let data: GlanceData?

    var state: GlanceState? { data.map { GlanceState.make($0, now: date, calendar: .current) } }
    var theme: DialTheme { data?.theme ?? .ember }
}

struct GlanceProvider: TimelineProvider {
    func placeholder(in context: Context) -> GlanceEntry { GlanceEntry(date: Date(), data: Self.sample) }

    func getSnapshot(in context: Context, completion: @escaping (GlanceEntry) -> Void) {
        completion(GlanceEntry(date: Date(), data: context.isPreview ? Self.sample : GlanceStore.load() ?? Self.sample))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GlanceEntry>) -> Void) {
        let data = GlanceStore.load()
        var entries = [GlanceEntry(date: Date(), data: data)]
        if let data {
            // One entry for every moment the picture changes by itself, a day ahead.
            var at = Date()
            let end = at.addingTimeInterval(86400)
            while entries.count < 12 {
                at = GlanceState.nextChange(data, now: at, calendar: .current)
                guard at < end else { break }
                entries.append(GlanceEntry(date: at, data: data))
            }
        }
        completion(Timeline(entries: entries, policy: .after(entries.last?.date.addingTimeInterval(3600) ?? Date())))
    }

    /// What the widget gallery shows: iron at 8:00, a two-hour gap.
    static var sample: GlanceData {
        GlanceData(timeline: ScheduleTimeline(Schedule(times: [480])), rules: GapRule.starting, doses: [], intakes: [], theme: .ember)
    }
}
