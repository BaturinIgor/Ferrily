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

    init(_ state: GlanceState?, now: Date = Date()) {
        switch state {
        case .window(_, let until):
            self.init(caption: "Gap ends", time: until, symbol: "cup.and.saucer.fill", canTake: false)
        case .blocked(let until):
            self.init(caption: "Iron from", time: until, symbol: "hourglass", canTake: true)
        case .takeNow:
            self.init(caption: "Time for iron", time: nil, symbol: "pills.fill", canTake: true)
        case .next(let date) where Calendar.current.isDate(date, inSameDayAs: now):
            self.init(caption: "Next iron", time: date, symbol: "clock", canTake: false)
        case .next:
            self.init(caption: "No iron today", time: nil, symbol: "moon.zzz.fill", canTake: false)
        case .nothingPlanned:
            self.init(caption: "No iron today", time: nil, symbol: "moon.zzz.fill", canTake: false)
        case nil:
            self.init(caption: "Open Ferrily to set up", time: nil, symbol: "circle.dashed", canTake: false)
        }
    }

    private init(caption: LocalizedStringKey, time: Date?, symbol: String, canTake: Bool) {
        self.caption = caption
        self.time = time
        self.symbol = symbol
        self.canTake = canTake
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
